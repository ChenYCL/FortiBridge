import SwiftUI

@main
struct FortiBridgeApp: App {
    @StateObject private var configStore = ConfigStore()
    @StateObject private var vpnManager = VPNManager()
    @StateObject private var logStore = LogStore()
    @StateObject private var autoStart = AutoStartService()

    private var menuIcon: String {
        switch vpnManager.state {
        case .connected: return "shield.lefthalf.filled"
        case .connecting, .disconnecting: return "shield"
        case .error: return "exclamationmark.shield"
        case .idle: return "shield"
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(configStore)
                .environmentObject(vpnManager)
                .environmentObject(logStore)
                .environmentObject(autoStart)
                .frame(minWidth: 780, minHeight: 540)
                .onAppear {
                    if let cfg = configStore.activeConfig, cfg.autoConnect, vpnManager.state == .idle {
                        vpnManager.connect(cfg)
                    }
                }
        }
        .defaultSize(width: 920, height: 620)

        Settings {
            SettingsView()
                .environmentObject(autoStart)
                .environmentObject(vpnManager)
                .environmentObject(configStore)
        }

        MenuBarExtra {
            MenuBarView()
                .environmentObject(configStore)
                .environmentObject(vpnManager)
        } label: {
            Label("FortiBridge", systemImage: menuIcon)
        }
        .menuBarExtraStyle(.window)
    }
}
