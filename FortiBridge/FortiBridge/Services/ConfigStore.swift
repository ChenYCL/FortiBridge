import Foundation
import SwiftUI

/// 配置仓库：多配置持久化到 Application Support，活动配置记录在案。
@MainActor
final class ConfigStore: ObservableObject {
    @Published private(set) var configs: [VPNConfig] = []
    @Published var activeConfigId: UUID?

    private let fileURL: URL = {
        let fm = FileManager.default
        let dir = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("FortiBridge", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("configs.json")
    }()

    init() { load() }

    // MARK: - 持久化
    private struct Snapshot: Codable {
        var configs: [VPNConfig]
        var activeConfigId: UUID?
    }
    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let snap = try? JSONDecoder().decode(Snapshot.self, from: data) else { return }
        configs = snap.configs
        activeConfigId = snap.activeConfigId ?? configs.first?.id
    }
    private func persist() {
        let snap = Snapshot(configs: configs, activeConfigId: activeConfigId)
        if let data = try? JSONEncoder().encode(snap) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    // MARK: - CRUD
    @discardableResult
    func upsert(_ config: VPNConfig) -> VPNConfig {
        var c = config
        if let idx = configs.firstIndex(where: { $0.id == c.id }) {
            configs[idx] = c
        } else {
            configs.append(c)
        }
        if activeConfigId == nil { activeConfigId = c.id }
        persist()
        return c
    }

    func delete(_ config: VPNConfig) {
        configs.removeAll { $0.id == config.id }
        KeychainHelper.deletePassword(for: config.id)
        if activeConfigId == config.id {
            activeConfigId = configs.first?.id
        }
        persist()
    }

    func setActive(_ id: UUID?) {
        activeConfigId = id
        persist()
    }

    func setPassword(_ password: String, for configId: UUID) {
        KeychainHelper.savePassword(password, for: configId)
    }

    func password(for configId: UUID) -> String? {
        KeychainHelper.loadPassword(for: configId)
    }

    var activeConfig: VPNConfig? {
        guard let id = activeConfigId else { return nil }
        return configs.first { $0.id == id }
    }
}
