import Foundation

/// 运行时依赖状态。ok=false 的项用户可在 UI 里点按钮修复（内置项不会缺，系统项/Helper 可操作）。
struct DependencyStatus: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let bundled: Bool          // true=随 app 自带；false=依赖系统/需安装
    let ok: Bool
    let detail: String
}

enum DependencyChecker {

    /// 检查全部依赖。bundle 的二进制/库若缺失说明 app 损坏；pppd 系统自带；Helper 需安装。
    static func checkAll() -> [DependencyStatus] {
        var r: [DependencyStatus] = []

        // 1. openfortivpn（内置）
        if let p = BinaryLocator.openfortivpnPath, FileManager.default.isExecutableFile(atPath: p) {
            r.append(.init(name: "openfortivpn 1.24.1", bundled: true, ok: true, detail: p))
        } else {
            r.append(.init(name: "openfortivpn", bundled: true, ok: false, detail: "内嵌二进制缺失（app 可能损坏，请重新构建）"))
        }

        // 2. OpenSSL dylib（内置）
        for lib in ["libssl.3.dylib", "libcrypto.3.dylib"] {
            let url = Bundle.main.url(forResource: lib, withExtension: nil)
            r.append(.init(name: "OpenSSL \(lib)", bundled: true, ok: url != nil,
                           detail: url?.path ?? "缺失"))
        }

        // 3. pppd（系统，macOS 自带，无法用 brew 装；缺失=系统异常）
        let pppd = "/usr/sbin/pppd"
        r.append(.init(name: "pppd（系统）", bundled: false,
                       ok: FileManager.default.isExecutableFile(atPath: pppd),
                       detail: FileManager.default.isExecutableFile(atPath: pppd) ? pppd : "系统 pppd 缺失，PPP 隧道不可用"))

        // 4. netstat（openfortivpn 路由管理用）
        let netstat = "/usr/sbin/netstat"
        r.append(.init(name: "netstat（系统）", bundled: false,
                       ok: FileManager.default.isExecutableFile(atPath: netstat), detail: netstat))

        // 5. 特权 Helper
        r.append(.init(name: "特权 Helper", bundled: false,
                       ok: HelperInstaller.isInstalled,
                       detail: HelperInstaller.isInstalled
                            ? "/Library/PrivilegedHelperTools/app.fortibridge.helper"
                            : "未安装（连接时自动装，或点右侧按钮）"))
        return r
    }

    static var allOk: Bool { checkAll().allSatisfy { $0.ok } }
    static var missingList: String {
        checkAll().filter { !$0.ok }.map { $0.name }.joined(separator: "、")
    }
}
