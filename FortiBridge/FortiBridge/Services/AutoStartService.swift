import Foundation
import ServiceManagement

/// 开机自启：用 SMAppService.mainApp 注册为登录项（macOS 13+）。
@MainActor
final class AutoStartService: ObservableObject {
    @Published var launchAtLogin: Bool
    private let service = SMAppService.mainApp

    init() {
        launchAtLogin = (service.status == .enabled)
    }

    func toggle(_ on: Bool) {
        do {
            if on { try service.register() }
            else { try service.unregister() }
            launchAtLogin = on
        } catch {
            print("autostart error: \(error.localizedDescription)")
        }
    }

    var statusText: String {
        switch service.status {
        case .enabled: return "已注册（开机自启）"
        case .notRegistered: return "未注册"
        case .requiresApproval: return "需在「系统设置 → 通用 → 登录项」批准"
        case .notFound: return "未找到"
        @unknown default: return "未知"
        }
    }
}
