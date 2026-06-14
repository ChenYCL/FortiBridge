import SwiftUI

struct ConfigDetailView: View {
    @EnvironmentObject var vpnManager: VPNManager
    @EnvironmentObject var logStore: LogStore
    @EnvironmentObject var configStore: ConfigStore
    let config: VPNConfig

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            LogView().environmentObject(logStore)
        }
    }

    // 从日志里提取 openfortivpn 建议信任的证书指纹
    private var suggestedDigest: String? {
        guard config.trustedCert.isEmpty else { return nil }
        guard let regex = try? NSRegularExpression(pattern: "(?:--trusted-cert=|trusted-cert\\s*=\\s*)([0-9a-fA-F]{64})") else { return nil }
        for line in logStore.lines.reversed() {
            let s = line.text
            let r = NSRange(s.startIndex..., in: s)
            if let m = regex.firstMatch(in: s, range: r),
               let rng = Range(m.range(at: 1), in: s) {
                return String(s[rng])
            }
        }
        return nil
    }

    private var header: some View {
        VStack(spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(config.name).font(.title2.bold())
                    Text("\(config.host.isEmpty ? "未设置主机" : "\(config.host):\(config.port)")  · \(config.username.isEmpty ? "无用户名" : config.username)")
                        .foregroundStyle(.secondary)
                }
                Spacer()
                StatusBadge(state: vpnManager.state)
            }

            HStack(spacing: 12) {
                Button { vpnManager.connect(config) } label: { Label("连接", systemImage: "network") }
                    .tint(.green).controlSize(.large)
                    .disabled(vpnManager.state == .connecting || vpnManager.state == .connected)
                Button { vpnManager.disconnect() } label: { Label("断开", systemImage: "stop.fill") }
                    .controlSize(.large)
                    .disabled(vpnManager.state == .idle || vpnManager.state == .disconnecting)
                Button { vpnManager.restart(config) } label: { Label("重启", systemImage: "arrow.clockwise") }
                    .controlSize(.large)
                    .disabled(vpnManager.state == .idle)
            }

            if let digest = suggestedDigest {
                // openfortivpn 报了证书校验失败并给出指纹 → 一键信任并重连
                VStack(alignment: .leading, spacing: 6) {
                    Label("网关使用自签证书，需要信任后才能连接", systemImage: "exclamationmark.shield")
                        .font(.callout).foregroundStyle(.orange)
                    Text(String(digest.prefix(32)) + "…").font(.system(.caption2, design: .monospaced)).foregroundStyle(.secondary)
                    Button {
                        var c = config
                        c.trustedCert = digest
                        configStore.upsert(c)
                        vpnManager.connect(c)
                    } label: { Label("🔒 信任此证书并重连", systemImage: "checkmark.shield.fill") }
                        .buttonStyle(.borderedProminent)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
            }

            if !vpnManager.lastError.isEmpty {
                Text(vpnManager.lastError).font(.callout).foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct StatusBadge: View {
    let state: VPNManager.ConnectionState
    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(state.label).font(.callout)
        }
        .padding(.horizontal, 10).padding(.vertical, 5)
        .background(color.opacity(0.12), in: Capsule())
    }
    private var color: Color {
        switch state {
        case .connected: return .green
        case .connecting, .disconnecting: return .orange
        case .error: return .red
        case .idle: return .gray
        }
    }
}
