import Foundation

/// App 与特权 Helper 之间的 XPC 协议。
/// helper 以 root 运行 openfortivpn；app 经此协议下发指令。
@objc protocol VPNHelperProtocol {
    /// 连接：dict["args"]=参数数组(以单元分隔符拼接)，dict["password"]=密码(经 stdin 喂给 openfortivpn)
    func connect(arguments: [String: String], withReply reply: @escaping (Bool, String) -> Void)

    /// 断开
    func disconnect(withReply reply: @escaping (Bool) -> Void)

    /// 重启（断开后立即重连）
    func restart(arguments: [String: String], withReply reply: @escaping (Bool, String) -> Void)

    /// 当前状态：idle / connecting / connected / disconnecting / error:<msg>
    func status(withReply reply: @escaping (String) -> Void)

    /// 存活探测
    func ping(withReply reply: @escaping (String) -> Void)
}

/// XPC mach 服务名（launchd plist 里注册的）
enum VPNXPCConstants {
    static let machServiceName = "app.fortibridge.helper"
}
