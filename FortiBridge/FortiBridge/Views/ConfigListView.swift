import SwiftUI

struct ConfigListView: View {
    @EnvironmentObject var configStore: ConfigStore
    @EnvironmentObject var vpnManager: VPNManager
    @Binding var editing: VPNConfig?

    var body: some View {
        List(selection: Binding(
            get: { configStore.activeConfigId },
            set: { configStore.setActive($0) }
        )) {
            ForEach(configStore.configs) { cfg in
                HStack(spacing: 10) {
                    Image(systemName: isCurrent(cfg.id) ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(isCurrent(cfg.id) ? .green : .secondary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(cfg.name).font(.body)
                        Text("\(cfg.host.isEmpty ? "未设置" : "\(cfg.host):\(cfg.port)")")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(.vertical, 4)
                .tag(cfg.id)
                .contextMenu {
                    Button("编辑") { editing = cfg }
                    Button("复制") { configStore.upsert(duplicate(cfg)) }
                    Button("删除", role: .destructive) { configStore.delete(cfg) }
                }
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { editing = VPNConfig(name: "新配置 \(configStore.configs.count + 1)", host: "") } label: {
                    Label("新增配置", systemImage: "plus")
                }
            }
        }
        .navigationTitle("配置")
    }

    private func isCurrent(_ id: UUID) -> Bool {
        configStore.activeConfigId == id && (vpnManager.state == .connected || vpnManager.state == .connecting)
    }
    private func duplicate(_ c: VPNConfig) -> VPNConfig {
        var d = c; d.id = UUID(); d.name = c.name + " 副本"; return d
    }
}
