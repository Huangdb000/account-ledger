import SwiftUI
import UIKit

// MARK: - 颜色分配（稳定：同一账号/应用颜色不变）

enum LedgerPalette {
    static let gradients: [(Color, Color)] = [
        (.blue, .purple),
        (.pink, .red),
        (.purple, .indigo),
        (.green, .teal),
        (.orange, .pink),
        (.cyan, .blue),
        (.mint, .green),
        (.yellow, .orange),
        (.indigo, .cyan),
        (.red, .orange),
    ]

    static func index(for key: String) -> Int {
        var hash: UInt64 = 5381
        for byte in key.utf8 {
            hash = (hash &* 33) &+ UInt64(byte)
        }
        return Int(hash % UInt64(gradients.count))
    }

    static func gradient(for key: String) -> LinearGradient {
        let pair = gradients[index(for: key)]
        return LinearGradient(colors: [pair.0, pair.1],
                              startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static func color(for key: String) -> Color {
        gradients[index(for: key)].0
    }
}

// MARK: - App 聚合（按应用名去重，反查账号）

struct AppGroup: Identifiable {
    let key: String          // 归一化应用名
    let name: String         // 显示名
    let bindings: [AppBinding]
    var id: String { key }
    var iconData: Data? { bindings.first(where: { $0.iconData != nil })?.iconData }
}

extension LedgerStore {
    static func appKey(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    var appGroups: [AppGroup] {
        var grouped: [String: [AppBinding]] = [:]
        for binding in data.bindings {
            grouped[Self.appKey(binding.appName), default: []].append(binding)
        }
        return grouped.map { key, bindings in
            AppGroup(key: key,
                     name: bindings.first?.appName ?? key,
                     bindings: bindings.sorted {
                         (identity(for: $0)?.value ?? "") < (identity(for: $1)?.value ?? "")
                     })
        }
        .sorted { $0.name.localizedCompare($1.name) == .orderedAscending }
    }

    func appGroup(forKey key: String) -> AppGroup? {
        appGroups.first { $0.key == key }
    }
}

// MARK: - App 图标占位（首字 + 彩色圆角块）

struct AppIconView: View {
    let name: String
    var iconData: Data? = nil
    var size: CGFloat = 36

    var body: some View {
        Group {
            if let iconData, let image = UIImage(data: iconData) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .clipShape(RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
            } else {
                RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                    .fill(LedgerPalette.gradient(for: LedgerStore.appKey(name)))
                    .frame(width: size, height: size)
                    .overlay {
                        Text(String(name.trimmingCharacters(in: .whitespaces).prefix(1)).uppercased())
                            .font(.system(size: size * 0.45, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                    }
            }
        }
    }
}

// MARK: - 全部 App（通过 App 反查账号）

struct AllAppsView: View {
    @EnvironmentObject private var store: LedgerStore
    @State private var keyword = ""

    private var groups: [AppGroup] {
        let all = store.appGroups
        let key = keyword.trimmingCharacters(in: .whitespaces).lowercased()
        guard !key.isEmpty else { return all }
        return all.filter { $0.key.contains(key) }
    }

    var body: some View {
        NavigationStack {
            Group {
                if store.appGroups.isEmpty {
                    ContentUnavailableView {
                        Label("还没有 App", systemImage: "square.grid.2x2")
                    } description: {
                        Text("先在「台账」里添加邮箱/手机号，\n再把绑定的应用记进去，这里会按 App 汇总。")
                    }
                } else if groups.isEmpty {
                    ContentUnavailableView.search(text: keyword)
                } else {
                    List(groups) { group in
                        NavigationLink(value: group.key) {
                            HStack(spacing: 12) {
                                AppIconView(name: group.name, iconData: group.iconData)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(group.name).font(.body.bold())
                                    Text(group.bindings.compactMap { store.identity(for: $0)?.value }
                                        .joined(separator: "、"))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Text("\(group.bindings.count) 个账号")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
            .navigationTitle("全部 App")
            .searchable(text: $keyword, prompt: "应用名")
            .navigationDestination(for: String.self) { key in
                AppDetailView(appKey: key)
            }
        }
    }
}

/// 一个 App 绑定的全部账号详情
struct AppDetailView: View {
    @EnvironmentObject private var store: LedgerStore
    let appKey: String
    @State private var editingBinding: AppBinding?

    var body: some View {
        Group {
            if let group = store.appGroup(forKey: appKey) {
                List {
                    Section {
                        HStack(spacing: 12) {
                            AppIconView(name: group.name, iconData: group.iconData, size: 48)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(group.name).font(.title3.bold())
                                Text("绑定了 \(group.bindings.count) 个账号")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    Section("绑定的账号") {
                        ForEach(group.bindings) { binding in
                            Button {
                                editingBinding = binding
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    if let owner = store.identity(for: binding) {
                                        HStack(spacing: 6) {
                                            Circle()
                                                .fill(LedgerPalette.color(for: owner.id.uuidString))
                                                .frame(width: 9, height: 9)
                                            Label("\(owner.kind.title)：\(owner.value)",
                                                  systemImage: owner.kind.systemImage)
                                                .font(.body.bold())
                                            if !owner.label.isEmpty {
                                                Text(owner.label)
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                            }
                                        }
                                    }
                                    BindingRow(binding: binding)
                                }
                            }
                            .tint(.primary)
                        }
                    }
                }
                .navigationTitle(group.name)
                .navigationBarTitleDisplayMode(.inline)
                .sheet(item: $editingBinding) { binding in
                    if let owner = store.identity(for: binding) {
                        BindingEditView(identity: owner, existing: binding)
                    }
                }
            } else {
                ContentUnavailableView("该 App 已被删除", systemImage: "trash")
            }
        }
    }
}

// MARK: - 关系图

private struct FramePreferenceKey: PreferenceKey {
    static var defaultValue: [String: CGRect] = [:]
    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) {
        value.merge(nextValue()) { _, new in new }
    }
}

private enum GraphSelection: Equatable {
    case identity(UUID)
    case app(String)
}

struct RelationGraphView: View {
    @EnvironmentObject private var store: LedgerStore
    @State private var selection: GraphSelection?
    @State private var frames: [String: CGRect] = [:]
    @State private var detailAppKey: String?

    private var emails: [Identity] { store.identities(of: .email) }
    private var phones: [Identity] { store.identities(of: .phone) }
    private var groups: [AppGroup] { store.appGroups }

    /// 当前高亮的账号 id 集合；nil 表示无选中（全部正常显示）
    private var highlightedIdentityIds: Set<UUID>? {
        switch selection {
        case .none: return nil
        case .identity(let id): return [id]
        case .app(let key):
            return Set(store.appGroup(forKey: key)?.bindings.map(\.identityId) ?? [])
        }
    }

    /// 当前高亮的 App key 集合
    private var highlightedAppKeys: Set<String>? {
        switch selection {
        case .none: return nil
        case .app(let key): return [key]
        case .identity(let id):
            return Set(store.data.bindings
                .filter { $0.identityId == id }
                .map { LedgerStore.appKey($0.appName) })
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if store.data.identities.isEmpty || groups.isEmpty {
                    ContentUnavailableView {
                        Label("关系图还是空的", systemImage: "point.3.connected.trianglepath.dotted")
                    } description: {
                        Text("先在「台账」里添加邮箱/手机号并记录绑定的应用，\n这里会画出账号和 App 的关系图。\n点账号看它的 App，点 App 反查绑定的账号。")
                    }
                } else {
                    graph
                }
            }
            .navigationTitle("关系图")
            .toolbar {
                if selection != nil {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("清除高亮") { selection = nil }
                    }
                }
            }
            .sheet(item: Binding(
                get: { detailAppKey.map { AppKeyWrapper(key: $0) } },
                set: { detailAppKey = $0?.key }
            )) { wrapper in
                NavigationStack {
                    AppDetailView(appKey: wrapper.key)
                }
                .presentationDetents([.medium, .large])
            }
        }
    }

    private var graph: some View {
        ScrollView {
            ZStack(alignment: .topLeading) {
                lines
                HStack(alignment: .top, spacing: 56) {
                    leftColumn
                        .frame(maxWidth: .infinity)
                    rightColumn
                        .frame(maxWidth: .infinity)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .coordinateSpace(name: "graph")
            .onPreferenceChange(FramePreferenceKey.self) { frames = $0 }
        }
    }

    // MARK: 连线

    private var lines: some View {
        Canvas { context, _ in
            for binding in store.data.bindings {
                let appKey = LedgerStore.appKey(binding.appName)
                guard let from = frames["id-\(binding.identityId.uuidString)"],
                      let to = frames["app-\(appKey)"] else { continue }
                let start = CGPoint(x: from.maxX, y: from.midY)
                let end = CGPoint(x: to.minX, y: to.midY)
                let dx = max(abs(end.x - start.x) * 0.55, 24)
                var path = Path()
                path.move(to: start)
                path.addCurve(to: end,
                              control1: CGPoint(x: start.x + dx, y: start.y),
                              control2: CGPoint(x: end.x - dx, y: end.y))

                let highlighted: Bool
                if let ids = highlightedIdentityIds, let keys = highlightedAppKeys {
                    highlighted = ids.contains(binding.identityId) && keys.contains(appKey)
                } else {
                    highlighted = true
                }
                let color = LedgerPalette.color(for: binding.identityId.uuidString)
                context.stroke(
                    path,
                    with: .color(color.opacity(selection == nil ? 0.55 : (highlighted ? 0.95 : 0.07))),
                    lineWidth: highlighted && selection != nil ? 2.4 : 1.4
                )
            }
        }
        .allowsHitTesting(false)
    }

    // MARK: 左列：账号卡片

    private var leftColumn: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !emails.isEmpty {
                sectionHeader("邮箱")
                ForEach(emails) { identityCard($0) }
            }
            if !phones.isEmpty {
                sectionHeader("手机号")
                    .padding(.top, emails.isEmpty ? 0 : 8)
                ForEach(phones) { identityCard($0) }
            }
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.caption.bold())
            .foregroundStyle(.secondary)
    }

    private func identityCard(_ identity: Identity) -> some View {
        let count = store.bindings(for: identity).count
        let dimmed = highlightedIdentityIds.map { !$0.contains(identity.id) } ?? false
        let isSelected = selection == .identity(identity.id)
        return Button {
            selection = isSelected ? nil : .identity(identity.id)
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Image(systemName: identity.kind.systemImage)
                        .font(.caption.bold())
                    Text("\(count)")
                        .font(.caption.bold())
                    Spacer()
                }
                Text(identity.label.isEmpty ? identity.kind.title : identity.label)
                    .font(.subheadline.bold())
                    .lineLimit(1)
                Text(identity.value)
                    .font(.caption2)
                    .opacity(0.85)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .foregroundStyle(.white)
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(LedgerPalette.gradient(for: identity.id.uuidString),
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.primary, lineWidth: 2.5)
                }
            }
            .shadow(color: LedgerPalette.color(for: identity.id.uuidString).opacity(0.35),
                    radius: 6, y: 3)
        }
        .buttonStyle(.plain)
        .opacity(dimmed ? 0.25 : 1)
        .background(frameReader(key: "id-\(identity.id.uuidString)"))
        .animation(.easeInOut(duration: 0.2), value: dimmed)
    }

    // MARK: 右列：App 列表

    private var rightColumn: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader("全部 App")
            ForEach(groups) { group in
                appRow(group)
            }
        }
    }

    private func appRow(_ group: AppGroup) -> some View {
        let dimmed = highlightedAppKeys.map { !$0.contains(group.key) } ?? false
        let isSelected = selection == .app(group.key)
        return Button {
            selection = .app(group.key)
            detailAppKey = group.key
        } label: {
            HStack(spacing: 9) {
                AppIconView(name: group.name, iconData: group.iconData, size: 34)
                VStack(alignment: .leading, spacing: 1) {
                    Text(group.name)
                        .font(.subheadline.bold())
                        .lineLimit(1)
                    Text("\(group.bindings.count) 个账号")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.secondary.opacity(0.12),
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.primary, lineWidth: 2.5)
                }
            }
        }
        .buttonStyle(.plain)
        .opacity(dimmed ? 0.25 : 1)
        .background(frameReader(key: "app-\(group.key)"))
        .animation(.easeInOut(duration: 0.2), value: dimmed)
    }

    private func frameReader(key: String) -> some View {
        GeometryReader { proxy in
            Color.clear.preference(
                key: FramePreferenceKey.self,
                value: [key: proxy.frame(in: .named("graph"))]
            )
        }
    }
}

private struct AppKeyWrapper: Identifiable {
    let key: String
    var id: String { key }
}
