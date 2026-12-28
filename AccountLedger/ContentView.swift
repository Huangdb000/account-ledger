import SwiftUI
import PhotosUI
import UIKit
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
    @State private var showingHistoryPicker = false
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
                                showingHistoryPicker = true
                            } label: {
                                Label("从历史应用选择", systemImage: "clock.arrow.circlepath")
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
                .sheet(isPresented: $showingHistoryPicker) {
                    HistoryPickerView(identity: identity)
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
        HStack(alignment: .top, spacing: 10) {
            AppIconView(name: binding.appName, iconData: binding.iconData, size: 38)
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
    @State private var iconData: Data?
    @State private var photoItem: PhotosPickerItem?

    var body: some View {
        NavigationStack {
            Form {
                Section("应用") {
                    TextField("应用名，如：微信", text: $appName)
                    TextField("用途备注（可选）", text: $purpose)
                }
                Section("自定义 App 图标") {
                    HStack(spacing: 12) {
                        AppIconView(name: appName.isEmpty ? "?" : appName,
                                    iconData: iconData, size: 52)
                        VStack(alignment: .leading, spacing: 6) {
                            PhotosPicker(selection: $photoItem, matching: .images) {
                                Label(iconData == nil ? "从相册选择" : "更换图标",
                                      systemImage: "photo.on.rectangle")
                            }
                            if iconData != nil {
                                Button(role: .destructive) {
                                    iconData = nil
                                    photoItem = nil
                                } label: {
                                    Label("移除，恢复默认", systemImage: "trash")
                                }
                            }
                        }
                    }
                    Text("不选则显示首字彩色块。图片会压缩后只存在本机，并随备份导出。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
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
                    iconData = existing.iconData
                }
            }
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                Task {
                    if let raw = try? await item.loadTransferable(type: Data.self),
                       let compressed = compressIconData(raw) {
                        iconData = compressed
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
            item.iconData = iconData
            store.updateBinding(item)
        } else {
            store.addBinding(AppBinding(
                identityId: identity.id,
                appName: name,
                registeredAt: hasDate ? registeredAt : nil,
                purpose: purpose,
                realName: realName,
                recovery: recovery,
                note: note,
                iconData: iconData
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

    /// 版本号读 Bundle，发版时改 project.yml 的 MARKETING_VERSION / CURRENT_PROJECT_VERSION 与 Release 的 run_number 对齐。
    private static var versionText: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "未知"
        let build = info?["CFBundleVersion"] as? String ?? "未知"
        return "\(version)（构建 \(build)）"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("概览") {
                    LabeledContent("邮箱", value: "\(store.identities(of: .email).count) 个")
                    LabeledContent("手机号", value: "\(store.identities(of: .phone).count) 个")
                    LabeledContent("绑定应用", value: "\(store.data.bindings.count) 个")
                    LabeledContent("历史应用", value: "\(store.historyApps.count) 个")
                }

                Section("历史应用") {
                    NavigationLink {
                        HistoryManageView()
                    } label: {
                        Label("管理历史应用", systemImage: "clock.arrow.circlepath")
                    }
                    Text("添加过的应用会自动保存在历史里（名称和图标），在账号详情里点「从历史应用选择」可复选快速添加。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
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

                Section("关于") {
                    LabeledContent("版本", value: Self.versionText)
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

// MARK: - 图标压缩（共用）

/// 把选中的图片压到 256px JPEG，控制体积
func compressIconData(_ raw: Data) -> Data? {
    guard let image = UIImage(data: raw) else { return nil }
    let maxSide: CGFloat = 256
    let scale = min(maxSide / image.size.width, maxSide / image.size.height, 1)
    let size = CGSize(width: image.size.width * scale,
                      height: image.size.height * scale)
    let renderer = UIGraphicsImageRenderer(size: size)
    let resized = renderer.image { _ in
        image.draw(in: CGRect(origin: .zero, size: size))
    }
    return resized.jpegData(compressionQuality: 0.8)
}

// MARK: - 历史应用：复选添加

struct HistoryPickerView: View {
    @EnvironmentObject private var store: LedgerStore
    @Environment(\.dismiss) private var dismiss
    let identity: Identity

    @State private var keyword = ""
    @State private var selected: Set<UUID> = []
    @State private var resultMessage: String?

    private var existingKeys: Set<String> {
        Set(store.bindings(for: identity).map { LedgerStore.appKey($0.appName) })
    }

    var body: some View {
        NavigationStack {
            Group {
                let items = store.searchHistory(keyword)
                if store.historyApps.isEmpty {
                    ContentUnavailableView {
                        Label("还没有历史应用", systemImage: "clock.arrow.circlepath")
                    } description: {
                        Text("添加过的应用会自动保存在这里，\n下次给别的账号添加时可以复选快速添加。")
                    }
                } else if items.isEmpty {
                    ContentUnavailableView.search(text: keyword)
                } else {
                    List(items) { app in
                        Button {
                            if selected.contains(app.id) {
                                selected.remove(app.id)
                            } else {
                                selected.insert(app.id)
                            }
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: selected.contains(app.id)
                                      ? "checkmark.circle.fill" : "circle")
                                    .font(.title3)
                                    .foregroundStyle(selected.contains(app.id) ? Color.accentColor : Color.secondary)
                                AppIconView(name: app.name, iconData: app.iconData, size: 38)
                                Text(app.name)
                                    .foregroundStyle(.primary)
                                Spacer()
                                if existingKeys.contains(LedgerStore.appKey(app.name)) {
                                    Text("已添加")
                                        .font(.caption2.bold())
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Color.secondary.opacity(0.15), in: Capsule())
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .tint(.primary)
                    }
                }
            }
            .navigationTitle("从历史应用选择")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $keyword, prompt: "搜索历史应用")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(selected.isEmpty ? "添加" : "添加（\(selected.count)）") {
                        confirmAdd()
                    }
                    .disabled(selected.isEmpty)
                }
            }
            .alert("添加结果", isPresented: Binding(
                get: { resultMessage != nil },
                set: { if !$0 { resultMessage = nil } }
            )) {
                Button("好", role: .cancel) { dismiss() }
            } message: {
                Text(resultMessage ?? "")
            }
        }
    }

    private func confirmAdd() {
        let chosen = store.historyApps.filter { selected.contains($0.id) }
        let result = store.addBindingsFromHistory(identity: identity, selected: chosen)
        if result.skipped > 0 {
            resultMessage = "已添加 \(result.added) 个应用，跳过 \(result.skipped) 个该账号已有的。"
        } else {
            resultMessage = "已添加 \(result.added) 个应用。"
        }
    }
}

// MARK: - 历史应用：管理（查看 / 删除 / 编辑）

struct HistoryManageView: View {
    @EnvironmentObject private var store: LedgerStore
    @State private var keyword = ""
    @State private var editingApp: HistoryApp?

    var body: some View {
        Group {
            let items = store.searchHistory(keyword)
            if store.historyApps.isEmpty {
                ContentUnavailableView {
                    Label("还没有历史应用", systemImage: "clock.arrow.circlepath")
                } description: {
                    Text("添加过的应用会自动保存在这里（名称和图标），\n删除绑定不会删历史。")
                }
            } else if items.isEmpty {
                ContentUnavailableView.search(text: keyword)
            } else {
                List {
                    ForEach(items) { app in
                        Button {
                            editingApp = app
                        } label: {
                            HStack(spacing: 12) {
                                AppIconView(name: app.name, iconData: app.iconData, size: 38)
                                Text(app.name)
                                    .foregroundStyle(.primary)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .contentShape(Rectangle())
                        }
                        .tint(.primary)
                    }
                    .onDelete { offsets in
                        for index in offsets {
                            store.deleteHistoryApp(items[index])
                        }
                    }
                }
            }
        }
        .navigationTitle("历史应用")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $keyword, prompt: "搜索历史应用")
        .sheet(item: $editingApp) { app in
            HistoryEditView(existing: app)
        }
    }
}

struct HistoryEditView: View {
    @EnvironmentObject private var store: LedgerStore
    @Environment(\.dismiss) private var dismiss
    let existing: HistoryApp

    @State private var name = ""
    @State private var iconData: Data?
    @State private var photoItem: PhotosPickerItem?

    var body: some View {
        NavigationStack {
            Form {
                Section("应用") {
                    TextField("应用名，如：微信", text: $name)
                }
                Section("自定义 App 图标") {
                    HStack(spacing: 12) {
                        AppIconView(name: name.isEmpty ? "?" : name,
                                    iconData: iconData, size: 52)
                        VStack(alignment: .leading, spacing: 6) {
                            PhotosPicker(selection: $photoItem, matching: .images) {
                                Label(iconData == nil ? "从相册选择" : "更换图标",
                                      systemImage: "photo.on.rectangle")
                            }
                            if iconData != nil {
                                Button(role: .destructive) {
                                    iconData = nil
                                    photoItem = nil
                                } label: {
                                    Label("移除，恢复默认", systemImage: "trash")
                                }
                            }
                        }
                    }
                    Text("修改只影响历史记录，不改已添加的绑定。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("编辑历史应用")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                name = existing.name
                iconData = existing.iconData
            }
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                Task {
                    if let raw = try? await item.loadTransferable(type: Data.self),
                       let compressed = compressIconData(raw) {
                        iconData = compressed
                    }
                }
            }
        }
    }

    private func save() {
        var item = existing
        item.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        item.iconData = iconData
        store.updateHistoryApp(item)
        dismiss()
    }
}
