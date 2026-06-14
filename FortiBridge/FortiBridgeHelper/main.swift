import Foundation

// =============================================================================
//  FortiBridgeHelper —— 特权（root）XPC LaunchDaemon
//  以 root 运行 openfortivpn；经 mach 服务 app.fortibridge.helper 与 app 通信。
//  通过 app 的 auth-install 安装到 /Library/PrivilegedHelperTools。
// =============================================================================

private let kMachService = "app.fortibridge.helper"
private let kLogPath = "/tmp/app.fortibridge.helper.log"

final class HelperListenerDelegate: NSObject, NSXPCListenerDelegate {
    func listener(_ listener: NSXPCListener,
                  shouldAcceptNewConnection newConnection: NSXPCConnection) -> Bool {
        let interface = NSXPCInterface(with: VPNHelperProtocol.self)
        newConnection.exportedInterface = interface
        newConnection.exportedObject = VPNController.shared
        newConnection.resume()
        return true
    }
}

enum VPNState {
    static let idle = "idle"
    static let connecting = "connecting"
    static let connected = "connected"
    static let disconnecting = "disconnecting"
    static func error(_ msg: String) -> String { "error:" + msg }
}

final class VPNController: NSObject, VPNHelperProtocol {
    static let shared = VPNController()

    private let queue = DispatchQueue(label: "app.fortibridge.helper.vpn")
    private var process: Process?
    private var stdinWrite: FileHandle?
    private var logHandle: FileHandle?
    private var stateValue: String = VPNState.idle {
        didSet { appendLog("[helper] state -> \(stateValue)") }
    }

    // MARK: connect
    func connect(arguments: [String: String], withReply reply: @escaping (Bool, String) -> Void) {
        queue.async {
            guard self.process == nil else { reply(false, "already running"); return }
            let binary = arguments["binary"] ?? "/usr/local/bin/openfortivpn"
            let sep: Character = "\u{1F}"
            let rawArgs = arguments["args"] ?? ""
            let args = rawArgs.split(separator: sep, omittingEmptySubsequences: true).map(String.init)
            let password = arguments["password"] ?? ""

            self.prepareLogHandle()
            self.appendLog("[helper] connect binary=\(binary) args=\(args.joined(separator: " "))")

            guard FileManager.default.isExecutableFile(atPath: binary) else {
                self.stateValue = VPNState.error("binary not executable: \(binary)")
                reply(false, self.stateValue); return
            }

            let p = Process()
            p.launchPath = binary
            p.arguments = args
            let stdoutPipe = Pipe()
            let stderrPipe = Pipe()
            let stdinPipe = Pipe()
            p.standardOutput = stdoutPipe
            p.standardError = stderrPipe
            p.standardInput = stdinPipe

            let logH = self.logHandle
            // 实时转发 + 连接成功检测
            let handleOut: (FileHandle) -> Void = { fh in
                let d = fh.availableData
                guard !d.isEmpty, let s = String(data: d, encoding: .utf8) else { return }
                logH?.write(d)
                if s.contains("Tunnel is up and running") || s.contains("Got addresses:") {
                    VPNController.shared.stateValue = VPNState.connected
                }
            }
            stdoutPipe.fileHandleForReading.readabilityHandler = handleOut
            stderrPipe.fileHandleForReading.readabilityHandler = handleOut

            p.terminationHandler = { proc in
                self.appendLog("[helper] openfortivpn exited status=\(proc.terminationStatus)")
                self.process = nil
                try? self.stdinWrite?.close()
                self.stdinWrite = nil
                self.stateValue = proc.terminationStatus == 0 ? VPNState.idle : VPNState.error("exit \(proc.terminationStatus)")
            }

            do { try p.run() } catch {
                self.stateValue = VPNState.error("spawn: \(error.localizedDescription)")
                reply(false, self.stateValue); return
            }
            // 喂密码（openfortivpn 握手阶段读 stdin 一行）
            if !password.isEmpty {
                let payload = password.data(using: .utf8)! + Data([0x0A])
                try? stdinPipe.fileHandleForWriting.write(contentsOf: payload)
            }
            self.stdinWrite = stdinPipe.fileHandleForWriting
            self.process = p
            self.stateValue = VPNState.connecting
            reply(true, self.stateValue)
        }
    }

    func disconnect(withReply reply: @escaping (Bool) -> Void) {
        queue.async {
            guard let p = self.process else { reply(true); return }
            self.stateValue = VPNState.disconnecting
            kill(p.processIdentifier, SIGTERM)
            self.queue.asyncAfter(deadline: .now() + 3.0) {
                if p.isRunning { kill(p.processIdentifier, SIGKILL) }
            }
            try? self.stdinWrite?.close()
            self.stdinWrite = nil
            reply(true)
        }
    }

    func restart(arguments: [String: String], withReply reply: @escaping (Bool, String) -> Void) {
        disconnect { _ in
            self.queue.asyncAfter(deadline: .now() + 0.8) {
                self.connect(arguments: arguments, withReply: reply)
            }
        }
    }

    func status(withReply reply: @escaping (String) -> Void) { reply(stateValue) }
    func ping(withReply reply: @escaping (String) -> Void) { reply("pong") }

    // MARK: 日志
    fileprivate func prepareLogHandle() {
        if !FileManager.default.fileExists(atPath: kLogPath) {
            FileManager.default.createFile(atPath: kLogPath, contents: nil)
        }
        try? FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: kLogPath)
        logHandle = FileHandle(forWritingAtPath: kLogPath)
        try? logHandle?.seekToEnd()
    }
    fileprivate func appendLog(_ line: String) {
        let row = "\(ISO8601DateFormatter().string(from: Date())) \(line)\n"
        if logHandle == nil { prepareLogHandle() }
        if let d = row.data(using: .utf8) { logHandle?.write(d) }
    }
}

// MARK: main
let delegate = HelperListenerDelegate()
let listener = NSXPCListener(machServiceName: kMachService)
listener.delegate = delegate
listener.resume()
FileHandle.standardError.write("FortiBridgeHelper ready\n".data(using: .utf8)!)
dispatchMain()
