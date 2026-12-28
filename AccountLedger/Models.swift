import Foundation

enum IdentityKind: String, Codable, CaseIterable, Identifiable {
    case email
    case phone

    var id: String { rawValue }

    var title: String {
        switch self {
        case .email: return "邮箱"
        case .phone: return "手机号"
        }
    }

    var systemImage: String {
        switch self {
        case .email: return "envelope.fill"
        case .phone: return "iphone"
        }
    }

    var placeholder: String {
        switch self {
        case .email: return "例如 example@mail.com"
        case .phone: return "例如 138****0000"
        }
    }
}

/// 一个邮箱或手机号
struct Identity: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var kind: IdentityKind
    var value: String
    var label: String = ""
    var note: String = ""
    var createdAt: Date = Date()
}

/// 某个邮箱/手机号绑定的一个应用
struct AppBinding: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var identityId: UUID
    var appName: String
    var registeredAt: Date? = nil
    var purpose: String = ""
    var realName: Bool = false
    var recovery: String = ""
    var note: String = ""
    /// 自定义 App 图标（压缩后的 JPEG 数据，可选字段，兼容旧数据）
    var iconData: Data? = nil
}

/// 历史应用：添加过的应用自动留存（名称 + 图标），方便复选快速添加。
/// 删除绑定不删历史；同名归一去重，图标以最近一次设置的为准。
struct HistoryApp: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var iconData: Data? = nil
    var updatedAt: Date = Date()
}

struct LedgerData: Codable {
    var identities: [Identity] = []
    var bindings: [AppBinding] = []
    /// nil 表示旧版本数据（无此字段），首次加载时从 bindings 自动生成；
    /// 生成后为数组（即使为空也保留，避免用户删光历史后又被重新生成）。
    var historyApps: [HistoryApp]? = nil
    var version: Int = 1
}

extension LedgerData {
    private enum CodingKeys: String, CodingKey {
        case identities, bindings, historyApps, version
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        identities = try container.decodeIfPresent([Identity].self, forKey: .identities) ?? []
        bindings = try container.decodeIfPresent([AppBinding].self, forKey: .bindings) ?? []
        historyApps = try container.decodeIfPresent([HistoryApp].self, forKey: .historyApps)
        version = try container.decodeIfPresent(Int.self, forKey: .version) ?? 1
    }
}

@MainActor
final class LedgerStore: ObservableObject {
    @Published var data: LedgerData = LedgerData() {
        didSet { save() }
    }

    private var fileURL: URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("ledger.json")
    }

    init() {
        load()
    }

    private func load() {
        guard let raw = try? Data(contentsOf: fileURL),
              var decoded = try? JSONDecoder.ledger.decode(LedgerData.self, from: raw) else {
            return
        }
        // 旧数据没有历史字段：从现有绑定自动生成
        if decoded.historyApps == nil {
            decoded.historyApps = Self.makeHistory(from: decoded.bindings)
        }
        data = decoded
    }

    /// 从绑定列表生成历史：同名归一去重，图标取最近一条带图标的
    private static func makeHistory(from bindings: [AppBinding]) -> [HistoryApp] {
        var result: [HistoryApp] = []
        for binding in bindings {
            let key = Self.appKey(binding.appName)
            guard !key.isEmpty else { continue }
            if let idx = result.firstIndex(where: { Self.appKey($0.name) == key }) {
                result[idx].name = binding.appName
                if let icon = binding.iconData {
                    result[idx].iconData = icon
                }
            } else {
                result.append(HistoryApp(name: binding.appName, iconData: binding.iconData))
            }
        }
        return result
    }

    private func save() {
        guard let raw = try? JSONEncoder.ledger.encode(data) else { return }
        try? raw.write(to: fileURL, options: .atomic)
    }

    // MARK: - 查询

    func identities(of kind: IdentityKind) -> [Identity] {
        data.identities
            .filter { $0.kind == kind }
            .sorted { $0.createdAt < $1.createdAt }
    }

    func bindings(for identity: Identity) -> [AppBinding] {
        data.bindings
            .filter { $0.identityId == identity.id }
            .sorted { $0.appName.localizedCompare($1.appName) == .orderedAscending }
    }

    func identity(for binding: AppBinding) -> Identity? {
        data.identities.first { $0.id == binding.identityId }
    }

    func searchBindings(_ keyword: String) -> [AppBinding] {
        let key = keyword.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !key.isEmpty else { return [] }
        return data.bindings.filter {
            $0.appName.lowercased().contains(key) || $0.purpose.lowercased().contains(key)
        }
        .sorted { $0.appName.localizedCompare($1.appName) == .orderedAscending }
    }

    // MARK: - 增删改

    func addIdentity(_ identity: Identity) {
        data.identities.append(identity)
    }

    func updateIdentity(_ identity: Identity) {
        guard let idx = data.identities.firstIndex(where: { $0.id == identity.id }) else { return }
        data.identities[idx] = identity
    }

    func deleteIdentity(_ identity: Identity) {
        data.bindings.removeAll { $0.identityId == identity.id }
        data.identities.removeAll { $0.id == identity.id }
    }

    func addBinding(_ binding: AppBinding) {
        data.bindings.append(binding)
        recordHistory(name: binding.appName, iconData: binding.iconData, overwriteIcon: false)
    }

    func updateBinding(_ binding: AppBinding) {
        guard let idx = data.bindings.firstIndex(where: { $0.id == binding.id }) else { return }
        data.bindings[idx] = binding
        // 编辑是最近一次设置，图标（含移除）同步到历史
        recordHistory(name: binding.appName, iconData: binding.iconData, overwriteIcon: true)
    }

    func deleteBinding(_ binding: AppBinding) {
        // 只删绑定，历史应用保留
        data.bindings.removeAll { $0.id == binding.id }
    }

    // MARK: - 历史应用

    /// 历史应用列表（按名称排序）
    var historyApps: [HistoryApp] {
        (data.historyApps ?? [])
            .sorted { $0.name.localizedCompare($1.name) == .orderedAscending }
    }

    func searchHistory(_ keyword: String) -> [HistoryApp] {
        let key = keyword.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !key.isEmpty else { return historyApps }
        return historyApps.filter { $0.name.lowercased().contains(key) }
    }

    /// 把应用记入历史：同名归一去重，名称以最近一次为准。
    /// overwriteIcon 为 true 时图标（含 nil 移除）以本次为准；
    /// 为 false 时本次没设图标则保留历史里已有的图标。
    private func recordHistory(name: String, iconData: Data?, overwriteIcon: Bool) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let key = Self.appKey(trimmed)
        guard !key.isEmpty else { return }
        var history = data.historyApps ?? []
        if let idx = history.firstIndex(where: { Self.appKey($0.name) == key }) {
            history[idx].name = trimmed
            if overwriteIcon || iconData != nil {
                history[idx].iconData = iconData
            }
            history[idx].updatedAt = Date()
        } else {
            history.append(HistoryApp(name: trimmed, iconData: iconData))
        }
        data.historyApps = history
    }

    /// 从历史复选批量添加到某账号：该账号已有的同名应用自动跳过。
    /// 返回 (实际添加数, 跳过数)。
    @discardableResult
    func addBindingsFromHistory(identity: Identity, selected: [HistoryApp]) -> (added: Int, skipped: Int) {
        let existingKeys = Set(bindings(for: identity).map { Self.appKey($0.appName) })
        var added = 0
        var skipped = 0
        var seen = Set<String>()
        for app in selected {
            let key = Self.appKey(app.name)
            if existingKeys.contains(key) || seen.contains(key) {
                skipped += 1
                continue
            }
            seen.insert(key)
            data.bindings.append(AppBinding(
                identityId: identity.id,
                appName: app.name,
                iconData: app.iconData
            ))
            added += 1
        }
        return (added, skipped)
    }

    /// 删除一条历史（不影响已添加的绑定）
    func deleteHistoryApp(_ app: HistoryApp) {
        data.historyApps?.removeAll { $0.id == app.id }
    }

    /// 编辑历史应用的名称/图标；改名后与已有历史重名则合并（保留本次图标优先）。
    func updateHistoryApp(_ app: HistoryApp) {
        var history = data.historyApps ?? []
        guard let idx = history.firstIndex(where: { $0.id == app.id }) else { return }
        var updated = app
        updated.name = app.name.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.updatedAt = Date()
        history[idx] = updated
        let key = Self.appKey(updated.name)
        history.removeAll { $0.id != updated.id && Self.appKey($0.name) == key }
        data.historyApps = history
    }

    // MARK: - 备份

    func exportData() -> Data? {
        try? JSONEncoder.ledger.encode(data)
    }

    func importData(_ raw: Data) -> Bool {
        guard var decoded = try? JSONDecoder.ledger.decode(LedgerData.self, from: raw) else {
            return false
        }
        // 旧备份没有历史字段：从绑定自动生成
        if decoded.historyApps == nil {
            decoded.historyApps = Self.makeHistory(from: decoded.bindings)
        }
        data = decoded
        return true
    }
}

extension JSONEncoder {
    static var ledger: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }
}

extension JSONDecoder {
    static var ledger: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
