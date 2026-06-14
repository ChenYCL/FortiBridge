import SwiftUI

struct ContentView: View {
    @EnvironmentObject var configStore: ConfigStore
    @State private var editing: VPNConfig?

    var body: some View {
        NavigationSplitView {
            ConfigListView(editing: $editing)
                .navigationSplitViewColumnWidth(min: 210, ideal: 250)
        } detail: {
            if let cfg = configStore.activeConfig {
                ConfigDetailView(config: cfg)
            } else {
                ContentUnavailableView("还没有配置",
                    systemImage: "network.badge.shield.half.filled",
                    description: Text("点左上角 + 添加一个 FortiVPN 配置"))
            }
        }
        .sheet(item: $editing) { draft in
            ConfigEditorView(draft: draft) { saved in
                configStore.upsert(saved)
            }
        }
    }
}
