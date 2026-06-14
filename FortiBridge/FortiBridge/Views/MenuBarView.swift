import SwiftUI

struct MenuBarView: View {
    @EnvironmentObject var configStore: ConfigStore
    @EnvironmentObject var vpnManager: VPNManager

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("FortiBridge").font(.headline)
                Spacer()
                Text(vpnManager.state.label)
                    .font(.caption)
                    .foregroundStyle(color(for: vpnManager.state))
            }
            Divider()
            if configStore.configs.isEmpty {
                Text("无配置，请打开主窗口添加").foregroundStyle(.secondary).font(.caption)
            } else {
                Text("快速连接").font(.caption).foregroundStyle(.secondary)
                ForEach(configStore.configs) { cfg in
                    Button {
                        configStore.setActive(cfg.id)
                        vpnManager.connect(cfg)
                    } label: {
                        HStack {
                            Image(systemName: configStore.activeConfigId == cfg.id ? "checkmark" : "")
                            Text(cfg.name)
                            Spacer()
                        }
                    }
                    .buttonStyle(.plain).padding(.vertical, 2)
                }
            }
            Divider()
            if vpnManager.state == .connected || vpnManager.state == .connecting {
                Button("断开当前连接") { vpnManager.disconnect() }
            }
            Button("打开 FortiBridge") { openMainWindow() }
            Divider()
            Button("退出 FortiBridge", role: .destructive) { NSApp.terminate(nil) }
        }
        .padding(10)
        .frame(width: 250)
    }

    private func color(for s: VPNManager.ConnectionState) -> Color {
        switch s {
        case .connected: return .green
        case .connecting, .disconnecting: return .orange
        case .error: return .red
        case .idle: return .secondary
        }
    }
    private func openMainWindow() {
        NSApp.activate(ignoringOtherApps: true)
        if let win = NSApp.windows.first(where: { $0.title == "FortiBridge" || $0.contentViewController == nil }) {
            win.makeKeyAndOrderFront(nil)
        } else {
            NSApp.windows.first?.makeKeyAndOrderFront(nil)
        }
    }
}
