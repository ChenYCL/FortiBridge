import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var autoStart: AutoStartService
    @EnvironmentObject var vpnManager: VPNManager
    @EnvironmentObject var configStore: ConfigStore
    @State private var deps: [DependencyStatus] = DependencyChecker.checkAll()
    @State private var msg = ""

    var body: some View {
        TabView {
            general.tabItem { Label("通用", systemImage: "gear") }
            environment.tabItem { Label("环境与依赖", systemImage: "checkmark.shield") }
            about.tabItem { Label("关于", systemImage: "info.circle") }
        }
        .frame(width: 580, height: 440)
    }

    // MARK: 通用
    private var general: some View {
        Form {
            Section("开机自启") {
                Toggle("登录时启动 FortiBridge", isOn: Binding(
                    get: { autoStart.launchAtLogin },
                    set: { autoStart.toggle($0) }
                ))
                Text(autoStart.statusText).font(.caption).foregroundStyle(.secondary)
            }
            Section("自动连接") {
                Text("各配置的「启动时自动连接」在编辑配置里单独开启。当前活动配置：\(configStore.activeConfig?.name ?? "无")")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(20)
    }

    // MARK: 环境与依赖
    private var environment: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("依赖状态").font(.headline)
                    Text(DependencyChecker.allOk ? "✅ 全部就绪，开箱即用" : "⚠️ 缺失：\(DependencyChecker.missingList)")
                        .font(.caption)
                        .foregroundStyle(DependencyChecker.allOk ? .green : .orange)
                }
                Spacer()
                Button { deps = DependencyChecker.checkAll() } label: { Label("重新检查", systemImage: "arrow.clockwise") }
            }

            List {
                ForEach(deps) { d in
                    HStack(spacing: 10) {
                        Image(systemName: d.ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .foregroundStyle(d.ok ? .green : .orange)
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(d.name).font(.body)
                                if d.bundled {
                                    Text("内置").font(.caption2).foregroundStyle(.blue)
                                        .padding(.horizontal, 6).padding(.vertical, 1)
                                        .background(.blue.opacity(0.12), in: Capsule())
                                }
                            }
                            Text(d.detail).font(.caption).foregroundStyle(.secondary)
                                .lineLimit(1).truncationMode(.middle)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 3)
                }
            }
            .frame(minHeight: 180)

            HStack {
                Button {
                    let r = HelperInstaller.install(); msg = r.1; deps = DependencyChecker.checkAll()
                } label: { Label("安装 / 重装特权 Helper", systemImage: "lock.shield.fill") }
                    .buttonStyle(.borderedProminent)
                Button(role: .destructive) {
                    let r = HelperInstaller.uninstall(); msg = r.1; deps = DependencyChecker.checkAll()
                } label: { Label("卸载 Helper", systemImage: "trash") }
                Spacer()
            }
            if !msg.isEmpty { Text(msg).font(.caption).foregroundStyle(.secondary) }
            Text("内置项（openfortivpn + OpenSSL）随 app 打包，无需额外安装。pppd 为 macOS 系统组件。首次连接会弹一次管理员密码安装 root Helper。")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(20)
        .onAppear { deps = DependencyChecker.checkAll() }
    }

    // MARK: 关于
    private var about: some View {
        Form {
            Section("关于") {
                Text("FortiBridge 🦊").font(.title3.bold())
                Text("封装 adrienverge/openfortivpn 的 macOS 原生客户端\n多配置 · 启停重启 · 实时日志 · 开机自启")
                    .font(.caption).foregroundStyle(.secondary)
                LabeledContent("openfortivpn", value: "1.24.1 (arm64, 内置)")
                LabeledContent("特权执行", value: "root LaunchDaemon + XPC")
            }
        }
        .padding(20)
    }
}
