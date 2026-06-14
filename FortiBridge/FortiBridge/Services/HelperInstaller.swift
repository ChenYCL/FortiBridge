import Foundation

/// 把内嵌 helper 安装为 root LaunchDaemon（经 osascript 提权的一次性 admin 安装）。
/// 资源平铺在 Contents/Resources/。
enum HelperInstaller {
    static let helperLabel = "app.fortibridge.helper"
    static let installPath = "/Library/PrivilegedHelperTools/app.fortibridge.helper"

    static var isInstalled: Bool {
        FileManager.default.isExecutableFile(atPath: installPath)
    }

    @discardableResult
    static func install() -> (ok: Bool, message: String) {
        guard let scriptURL = Bundle.main.url(forResource: "install-helper", withExtension: "sh") else {
            return (false, "找不到内嵌 install-helper.sh")
        }
        let scriptPath = scriptURL.path
        let appPath = Bundle.main.bundlePath
        let apple =
            "do shell script \"/bin/bash \" & quoted form of \"" + scriptPath +
            "\" & \" \" & quoted form of \"" + appPath + "\" with administrator privileges"
        return runOSA(apple, successAfter: { isInstalled }, okMsg: "helper 已安装", failPrefix: "安装失败")
    }

    @discardableResult
    static func uninstall() -> (Bool, String) {
        let apple = "do shell script \"launchctl bootout system/app.fortibridge.helper 2>/dev/null; rm -f /Library/PrivilegedHelperTools/app.fortibridge.helper /Library/LaunchDaemons/app.fortibridge.helper.plist; echo done\" with administrator privileges"
        return runOSA(apple, successAfter: { !isInstalled }, okMsg: "已卸载", failPrefix: "卸载失败")
    }

    // 注意：successAfter 必须是闭包——在 osascript 跑完后求值，否则会捕获安装前的陈旧状态。
    private static func runOSA(_ apple: String, successAfter check: () -> Bool, okMsg: String, failPrefix: String) -> (Bool, String) {
        let p = Process()
        p.launchPath = "/usr/bin/osascript"
        p.arguments = ["-e", apple]
        let pipe = Pipe(); p.standardOutput = pipe; p.standardError = pipe
        do { try p.run(); p.waitUntilExit() } catch {
            return (false, "osascript 启动失败: \(error.localizedDescription)")
        }
        let out = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        if p.terminationStatus == 0 && check() { return (true, okMsg) }
        return (false, "\(failPrefix) (exit \(p.terminationStatus)): \(out)")
    }
}
