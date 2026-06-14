import Foundation
import Combine

@MainActor
final class VPNManager: ObservableObject {
    enum ConnectionState: String, Equatable {
        case idle, connecting, connected, disconnecting, error
        var label: String {
            switch self {
            case .idle: return "未连接"
            case .connecting: return "连接中…"
            case .connected: return "已连接"
            case .disconnecting: return "断开中…"
            case .error: return "错误"
            }
        }
        var color: String {
            switch self {
            case .connected: return "green"
            case .connecting, .disconnecting: return "orange"
            case .error: return "red"
            case .idle: return "secondary"
            }
        }
    }

    @Published private(set) var state: ConnectionState = .idle
    @Published var lastError: String = ""

    private var connection: NSXPCConnection?
    private var pollTimer: Timer?

    var needsHelperInstall: Bool { !HelperInstaller.isInstalled }

    private func openConnection() {
        guard connection == nil else { return }
        let c = NSXPCConnection(machServiceName: VPNXPCConstants.machServiceName, options: .privileged)
        c.remoteObjectInterface = NSXPCInterface(with: VPNHelperProtocol.self)
        c.invalidationHandler = { [weak self] in
            Task { @MainActor in self?.connection = nil }
        }
        c.resume()
        connection = c
    }

    private func proxy() -> VPNHelperProtocol? {
        openConnection()
        return connection?.remoteObjectProxyWithErrorHandler { [weak self] err in
            Task { @MainActor in self?.lastError = "helper 连接失败: \(err.localizedDescription)" }
        } as? VPNHelperProtocol
    }

    @discardableResult
    func ensureHelper() -> (Bool, String) {
        if HelperInstaller.isInstalled { return (true, "ready") }
        return HelperInstaller.install()
    }

    func connect(_ config: VPNConfig) {
        guard FileManager.default.isExecutableFile(atPath: "/usr/sbin/pppd") else {
            state = .error; lastError = "系统缺少 pppd（/usr/sbin/pppd），PPP 隧道不可用，请在「系统设置」检查 macOS 完整性"; return
        }
        guard let binary = BinaryLocator.openfortivpnPath else {
            state = .error; lastError = "找不到内嵌 openfortivpn 二进制"; return
        }
        let h = ensureHelper()
        guard h.0 else { state = .error; lastError = h.1; return }
        var args = config.toXPCDict(password: KeychainHelper.loadPassword(for: config.id) ?? "")
        args["binary"] = binary
        state = .connecting; lastError = ""
        proxy()?.connect(arguments: args) { [weak self] ok, msg in
            Task { @MainActor in if !ok { self?.state = .error; self?.lastError = msg } }
        }
        startPolling()
    }

    func disconnect() {
        state = .disconnecting
        proxy()?.disconnect { _ in }
    }

    func restart(_ config: VPNConfig) {
        guard let binary = BinaryLocator.openfortivpnPath else { return }
        var args = config.toXPCDict(password: KeychainHelper.loadPassword(for: config.id) ?? "")
        args["binary"] = binary
        state = .connecting
        proxy()?.restart(arguments: args) { [weak self] ok, msg in
            Task { @MainActor in if !ok { self?.state = .error; self?.lastError = msg } }
        }
    }

    private func startPolling() {
        pollTimer?.invalidate()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.proxy()?.status { raw in
                Task { @MainActor in self.applyState(raw) }
            }
        }
    }
    private func stopPolling() { pollTimer?.invalidate(); pollTimer = nil }

    private func applyState(_ raw: String) {
        if raw.hasPrefix("error:") {
            state = .error; lastError = String(raw.dropFirst(6)); stopPolling(); return
        }
        switch raw {
        case "connected": state = .connected
        case "connecting": state = .connecting
        case "disconnecting": state = .disconnecting
        case "idle":
            if state != .idle { state = .idle; stopPolling() }
        default: break
        }
    }
}
