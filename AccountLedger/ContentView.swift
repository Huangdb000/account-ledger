import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    var body: some View {
        TabView {
            HomeView()
                .tabItem { Label("台账", systemImage: "list.bullet.rectangle.fill") }
            AllAppsView()
                .tabItem { Label("全部 App", systemImage: "square.grid.2x2.fill") }
            RelationGraphView()
                .tabItem { Label("关系图", systemImage: "point.3.connected.trianglepath.dotted") }
            SearchView()
                .tabItem { Label("搜索", systemImage: "magnifyingglass") }
            SettingsView()
                .tabItem { Label("设置", systemImage: "gearshape.fill") }
        }
    }
}

// MARK: - 首页：邮箱 / 手机号分类

struct HomeView: View {
    @EnvironmentObject private var store: LedgerStore
    @State private var kind: IdentityKind = .email
    @State private var showingAdd = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("分类", selection: $kind) {
                    ForEach(IdentityKind.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .padding([.horizontal, .top])

                let items = store.identities(of: kind)
                if items.isEmpty {
                    ContentUnavailableView {
                        Label("还没有\(kind.title)", systemImage: kind.systemImage)
                    } description: {
                        Text("点右上角 + 添加你的\(kind.title)，\n再把绑定的应用记到它下面。")
                    } actions: {
                        Button("添加\(kind.title)") { showingAdd = true }
                            .buttonStyle(.borderedProminent)
                    }
                    .frame(maxHeight: .infinity)
                } else {
                    List {
                        ForEach(items) { identity in
                            NavigationLink(value: identity) {
                                IdentityRow(identity: identity,
                                            bindingCount: store.bindings(for: identity).count)
                            }
                        }
                        .onDelete { offsets in
                            for index in offsets {
                                store.deleteIdentity(items[index])
                            }
                        }
                    }
                }
            }
            .navigationTitle("账号台账")
            .navigationDestination(for: Identity.self) { identity in
                IdentityDetailView(identityId: identity.id)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAdd = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingAdd) {
                IdentityEditView(kind: kind, existing: nil)
            }
        }
    }
}

struct IdentityRow: View {
    let identity: Identity
    let bindingCount: Int

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: identity.kind.systemImage)
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(identity.value)
                    .font(.body.bold())
                if !identity.label.isEmpty {
                    Text(identity.label)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Text("\(bindingCount) 个应用")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - 详情：绑定的应用列表

struct IdentityDetailView: View {
    @EnvironmentObject private var store: LedgerStore
    let identityId: UUID
    @State private var showingAddBinding = false
    @State private var showingEditIdentity = false
    @State private var editingBinding: AppBinding?

    private var identity: Identity? {
        store.data.identities.first { $0.id == identityId }
    }

    var body: some View {
        Group {
            if let identity {
                let items = store.bindings(for: identity)
                List {
                    Section {
                        LabeledContent("类型", value: identity.kind.title)
                        LabeledContent(identity.kind.title, value: identity.value)
                        if !identity.label.isEmpty {
                            LabeledContent("备注名", value: identity.label)
                        }
                        if !identity.note.isEmpty {
                            LabeledContent("备注", value: identity.note)
                        }
                    }

                    Section("绑定的应用（\(items.count)）") {
                        if items.isEmpty {
                            Text("还没有记录应用，点右上角 + 添加。")
                                .foregroundStyle(.secondary)
                        }
                        ForEach(items) { binding in
                            Button {
                                editingBinding = binding
                            } label: {
                                BindingRow(binding: binding)
                            }
                            .tint(.primary)
                        }
                        .onDelete { offsets in
                            for index in offsets {
                                store.deleteBinding(items[index])
                            }
                        }
                    }
                }
                .navigationTitle(identity.label.isEmpty ? identity.value : identity.label)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            Button {
                                showingAddBinding = true
                            } label: {
                                Label("添加应用", systemImage: "plus")
                            }
                            Button {
                                showingEditIdentity = true
                            } label: {
                                Label("编辑\(identity.kind.title)", systemImage: "pencil")
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                        }
                    }
                }
                .sheet(isPresented: $showingAddBinding) {
                    BindingEditView(identity: identity, existing: nil)
                }
                .sheet(isPresented: $showingEditIdentity) {
                    IdentityEditView(kind: identity.kind, existing: identity)
                }
                .sheet(item: $editingBinding) { binding in
                    BindingEditView(identity: identity, existing: binding)
                }
            } else {
                ContentUnavailableView("该条目已被删除", systemImage: "trash")
            }
        }
    }
}

struct BindingRow: View {
    let binding: AppBinding

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(binding.appName)
                    .font(.body.bold())
                if binding.realName {
                    Text("实名")
                        .font(.caption2.bold())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.orange.opacity(0.2), in: Capsule())
                        .foregroundStyle(.orange)
                }
                Spacer()
                if let date = binding.registeredAt {
                    Text(date, format: .dateTime.year().month().day())
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            if !binding.purpose.isEmpty {
                Text(binding.purpose)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if !binding.recovery.isEmpty {
                Text("找回方式：\(binding.recovery)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if !binding.note.isEmpty {
                Text(binding.note)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}

// MARK: - 编辑邮箱/手机号

struct IdentityEditView: View {
    @EnvironmentObject private var store: LedgerStore
    @Environment(\.dismiss) private var dismiss
    let kind: IdentityKind
    let existing: Identity?

    @State private var value = ""
    @State private var label = ""
    @State private var note = ""

    var body: some View {
        NavigationStack {
            Form {
                Section(kind.title) {
                    TextField(kind.placeholder, text: $value)
                        .keyboardType(kind == .email ? .emailAddress : .phonePad)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("备注名（可选，如：主力邮箱）", text: $label)
                }
                Section("备注") {
                    TextField("可选", text: $note, axis: .vertical)
                        .lineLimit(3...6)
                }
            }
            .navigationTitle(existing == nil ? "添加\(kind.title)" : "编辑\(kind.title)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled(value.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                if let existing {
                    value = existing.value
                    label = existing.label
                    note = existing.note
                }
            }
        }
    }

    private func save() {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if var item = existing {
            item.value = trimmed
            item.label = label
            item.note = note
            store.updateIdentity(item)
        } else {
            store.addIdentity(Identity(kind: kind, value: trimmed, label: label, note: note))
        }
        dismiss()
    }
}

// MARK: - 编辑绑定应用

struct BindingEditView: View {
    @EnvironmentObject private var store: LedgerStore
    @Environment(\.dismiss) private var dismiss
    let identity: Identity
    let existing: AppBinding?

    @State private var appName = ""
    @State private var hasDate = false
    @State private var registeredAt = Date()
    @State private var purpose = ""
    @State private var realName = false
    @State private var recovery = ""
    @State private var note = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("应用") {
                    TextField("应用名，如：微信", text: $appName)
                    TextField("用途备注（可选）", text: $purpose)
                }
                Section("注册信息") {
                    Toggle("记录注册时间", isOn: $hasDate)
                    if hasDate {
                        DatePicker("注册时间", selection: $registeredAt, displayedComponents: .date)
                    }
                    Toggle("已实名认证", isOn: $realName)
                    TextField("找回方式（可选，如：邮箱验证码）", text: $recovery)
                }
                Section("备注") {
                    TextField("可选", text: $note, axis: .vertical)
                        .lineLimit(3...6)
                }
                Section {
                    Text("绑定在：\(identity.value)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle(existing == nil ? "添加应用" : "编辑应用")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled(appName.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                if let existing {
                    appName = existing.appName
                    purpose = existing.purpose
                    realName = existing.realName
                    recovery = existing.recovery
                    note = existing.note
                    if let date = existing.registeredAt {
                        hasDate = true
                        registeredAt = date
                    }
                }
            }
        }
    }

    private func save() {
        let name = appName.trimmingCharacters(in: .whitespacesAndNewlines)
        if var item = existing {
            item.appName = name
            item.purpose = purpose
            item.realName = realName
            item.recovery = recovery
            item.note = note
            item.registeredAt = hasDate ? registeredAt : nil
            store.updateBinding(item)
        } else {
            store.addBinding(AppBinding(
                identityId: identity.id,
                appName: name,
                registeredAt: hasDate ? registeredAt : nil,
                purpose: purpose,
                realName: realName,
                recovery: recovery,
                note: note
            ))
        }
        dismiss()
    }
}

// MARK: - 搜索

struct SearchView: View {
    @EnvironmentObject private var store: LedgerStore
    @State private var keyword = ""

    var body: some View {
        NavigationStack {
            Group {
                if keyword.trimmingCharacters(in: .whitespaces).isEmpty {
                    ContentUnavailableView {
                        Label("搜索应用", systemImage: "magnifyingglass")
                    } description: {
                        Text("输入应用名，查看它绑在哪个邮箱或手机号上。\n换号、注销前查一遍，避免漏掉。")
                    }
                } else {
                    let results = store.searchBindings(keyword)
                    if results.isEmpty {
                        ContentUnavailableView.search(text: keyword)
                    } else {
                        List(results) { binding in
                            VStack(alignment: .leading, spacing: 4) {
                                BindingRow(binding: binding)
                                if let owner = store.identity(for: binding) {
                                    Label("\(owner.kind.title)：\(owner.value)",
                                          systemImage: owner.kind.systemImage)
                                        .font(.caption.bold())
                                        .foregroundStyle(.tint)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
            .navigationTitle("搜索")
            .searchable(text: $keyword, prompt: "应用名")
        }
    }
}

// MARK: - 设置：Face ID 锁、备份

struct SettingsView: View {
    @EnvironmentObject private var store: LedgerStore
    @AppStorage("faceIDLockEnabled") private var lockEnabled = false
    @State private var showingImporter = false
    @State private var showingImportConfirm = false
    @State private var pendingImport: Data?
    @State private var message: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("概览") {
                    LabeledContent("邮箱", value: "\(store.identities(of: .email).count) 个")
                    LabeledContent("手机号", value: "\(store.identities(of: .phone).count) 个")
                    LabeledContent("绑定应用", value: "\(store.data.bindings.count) 个")
                }

                Section("安全") {
                    Toggle("Face ID / 密码锁", isOn: $lockEnabled)
                    Text("数据只保存在这台手机本地，不上传任何服务器。本 App 不保存密码，密码请放在密码管理器里。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("备份") {
                    if let raw = store.exportData() {
                        ShareLink(
                            item: BackupFile(data: raw),
                            preview: SharePreview("账号台账备份.json")
                        ) {
                            Label("导出备份（JSON）", systemImage: "square.and.arrow.up")
                        }
                    }
                    Button {
                        showingImporter = true
                    } label: {
                        Label("导入备份（JSON）", systemImage: "square.and.arrow.down")
                    }
                    Text("导入会覆盖当前全部数据，请先确认备份文件无误。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("设置")
            .fileImporter(isPresented: $showingImporter,
                          allowedContentTypes: [.json]) { result in
                switch result {
                case .success(let url):
                    let accessed = url.startAccessingSecurityScopedResource()
                    defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                    if let raw = try? Data(contentsOf: url) {
                        pendingImport = raw
                        showingImportConfirm = true
                    } else {
                        message = "读取文件失败"
                    }
                case .failure:
                    message = "选择文件失败"
                }
            }
            .confirmationDialog("导入将覆盖当前全部数据，确定吗？",
                                isPresented: $showingImportConfirm,
                                titleVisibility: .visible) {
                Button("覆盖导入", role: .destructive) {
                    if let raw = pendingImport {
                        message = store.importData(raw) ? "导入成功" : "文件格式不正确，导入失败"
                    }
                    pendingImport = nil
                }
                Button("取消", role: .cancel) { pendingImport = nil }
            }
            .alert("提示", isPresented: Binding(
                get: { message != nil },
                set: { if !$0 { message = nil } }
            )) {
                Button("好", role: .cancel) {}
            } message: {
                Text(message ?? "")
            }
        }
    }
}

struct BackupFile: Transferable {
    let data: Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .json) { file in
            file.data
        }
        .suggestedFileName("账号台账备份.json")
    }
}
