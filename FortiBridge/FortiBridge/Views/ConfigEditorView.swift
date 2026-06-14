import SwiftUI

struct ConfigEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @State var draft: VPNConfig
    @State private var password: String = ""
    let onSave: (VPNConfig) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(draft.name.isEmpty ? "新配置" : draft.name).font(.headline)
            ScrollView {
                Form {
                    Section("连接") {
                        TextField("名称", text: $draft.name)
                        TextField("主机 host", text: $draft.host).autocorrectionDisabled()
                        Stepper("端口：\(draft.port)", value: $draft.port, in: 1...65535)
                        TextField("用户名", text: $draft.username).autocorrectionDisabled()
                        SecureField("密码（存入 Keychain）", text: $password)
                    }
                    Section("证书") {
                        TextField("受信证书指纹 --trusted-cert", text: $draft.trustedCert)
                        TextField("CA 证书 --ca-file", text: $draft.caCertPath)
                        TextField("客户端证书 --user-cert", text: $draft.userCertPath)
                        TextField("客户端私钥 --user-key", text: $draft.userKeyPath)
                    }
                    Section("选项") {
                        Toggle("设置路由 --set-routes", isOn: $draft.setRoutes)
                        Toggle("设置 DNS --set-dns", isOn: $draft.setDNS)
                        Toggle("半互联网路由 --half-internet-routes", isOn: $draft.halfInternetRoutes)
                        Toggle("使用对端 DNS --pppd-use-peerdns", isOn: $draft.pppdUsePeerdns)
                        Toggle("启动时自动连接", isOn: $draft.autoConnect)
                        TextField("附加参数", text: $draft.extraArgs)
                    }
                }
            }
            HStack {
                Spacer()
                Button("取消", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button("保存") {
                    onSave(draft)
                    if !password.isEmpty { KeychainHelper.savePassword(password, for: draft.id) }
                    dismiss()
                }.keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent)
            }
        }
        .padding()
        .frame(width: 500, height: 600)
        .onAppear { password = KeychainHelper.loadPassword(for: draft.id) ?? "" }
    }
}
