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

struct LedgerData: Codable {
    var identities: [Identity] = []
    var bindings: [AppBinding] = []
    var version: Int = 1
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
              let decoded = try? JSONDecoder.ledger.decode(LedgerData.self, from: raw) else {
            return
        }
        data = decoded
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
    }

    func updateBinding(_ binding: AppBinding) {
        guard let idx = data.bindings.firstIndex(where: { $0.id == binding.id }) else { return }
        data.bindings[idx] = binding
    }

    func deleteBinding(_ binding: AppBinding) {
        data.bindings.removeAll { $0.id == binding.id }
    }

    // MARK: - 备份

    func exportData() -> Data? {
        try? JSONEncoder.ledger.encode(data)
    }

    func importData(_ raw: Data) -> Bool {
        guard let decoded = try? JSONDecoder.ledger.decode(LedgerData.self, from: raw) else {
            return false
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
