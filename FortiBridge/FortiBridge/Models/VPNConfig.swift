import Foundation

/// 一个 FortiVPN 连接配置（对应 openfortivpn 的一组参数）。
/// 密码不在此结构体内持久化，单独走 Keychain（见 KeychainHelper）。
struct VPNConfig: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var name: String
    var host: String
    var port: Int = 10443
    var username: String = ""

    /// 证书指纹（--trusted-cert），信任固定
    var trustedCert: String = ""
    /// CA 证书文件路径（--ca-file）
    var caCertPath: String = ""
    /// 客户端证书（--user-cert）
    var userCertPath: String = ""
    /// 客户端私钥（--user-key）
    var userKeyPath: String = ""
    /// --set-routes / --no-routes
    var setRoutes: Bool = true
    /// --set-dns / --no-dns
    var setDNS: Bool = true
    /// --half-internet-routes
    var halfInternetRoutes: Bool = false
    /// --pppd-use-peerdns
    var pppdUsePeerdns: Bool = false
    /// 自由附加参数（原样追加在 openfortivpn 命令后）
    var extraArgs: String = ""
    /// 启动时自动连接
    var autoConnect: Bool = false

    /// 转成 openfortivpn 命令行参数数组（不含 host:port、不含密码）
    /// 密码由 helper 通过 stdin 喂给 openfortivpn。
    /// 注意：带可选值的选项必须用 = 形式（--set-routes=1），否则裸 --set-routes 会吞掉下一个 token。
    func toArguments() -> [String] {
        var args: [String] = []
        args += ["-c", "/dev/null"]   // 压掉编译期 prefix 的默认 config 路径 warning
        if !trustedCert.isEmpty { args += ["--trusted-cert=\(trustedCert)"] }
        if !caCertPath.isEmpty { args += ["--ca-file", caCertPath] }
        if !userCertPath.isEmpty { args += ["--user-cert", userCertPath] }
        if !userKeyPath.isEmpty { args += ["--user-key", userKeyPath] }
        args += ["--set-routes=\(setRoutes ? 1 : 0)"]
        args += ["--set-dns=\(setDNS ? 1 : 0)"]
        if halfInternetRoutes { args += ["--half-internet-routes=1"] }
        if pppdUsePeerdns { args += ["--pppd-use-peerdns=1"] }
        if !username.isEmpty { args += ["--username", username] }
        // 末尾是 host:port
        args += ["\(host):\(port)"]
        return args
    }

    /// 序列化给 XPC helper 的字典（含密码，仅在本地 IPC 传输）
    func toXPCDict(password: String) -> [String: String] {
        var d: [String: String] = [
            "args": toArguments().joined(separator: "\u{1F}"), // 用单元分隔符避免与空格混淆
            "password": password
        ]
        return d
    }
}
