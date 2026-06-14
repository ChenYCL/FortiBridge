# 架构

## 双进程：用户态 App + root Helper

openfortivpn 必须 **root** 运行（要起 pppd 和 utun 接口）；而 GUI app 出于安全只能以当前用户运行。所以 FortiBridge 采用经典的 **特权 Helper + XPC** 模式：

### 1. FortiBridge.app（用户态，SwiftUI）
- 配置管理（CRUD）、Keychain 密码、日志查看、菜单栏
- 需要操作 VPN 时，经 XPC 把命令发给 root helper
- 经 `osascript … with administrator privileges` **一次性**把 helper 安装成 root LaunchDaemon（首次连接弹一次密码，之后不再弹）

### 2. app.fortibridge.helper（root LaunchDaemon）
- 安装位置：`/Library/PrivilegedHelperTools/app.fortibridge.helper`
- launchd plist：`/Library/LaunchDaemons/app.fortibridge.helper.plist`（`KeepAlive` + `MachServices`）
- 注册 mach 服务 `app.fortibridge.helper`，对外提供 `VPNHelperProtocol`
- 收到 `connect` 后用 `Process` 启动**内嵌的 openfortivpn**，密码经 stdin 喂入
- 实时把 openfortivpn 的 stdout/stderr 写到 `/tmp/app.fortibridge.helper.log`（0644，app 端 tail）

## XPC 协议（`VPNHelperProtocol`）

| 方法 | 作用 |
|---|---|
| `connect(arguments, reply)` | 启动 openfortivpn；`arguments` 含 binary 路径、openfortivpn 参数（用 `\u{1F}` 单元分隔符拼接）、密码 |
| `disconnect(reply)` | SIGTERM 优雅停止，3s 后 SIGKILL 兜底 |
| `restart(arguments, reply)` | disconnect → 0.8s 后 connect |
| `status(reply)` | 返回 `idle/connecting/connected/disconnecting/error:<msg>` |
| `ping(reply)` | 存活探测 |

连接成功的判定：helper 在 stdout 流里检测 `Tunnel is up and running` / `Got addresses:`，把状态置为 `connected`。app 端每秒轮询 `status` 刷新 UI。

## 为什么不用 SMJobBless

SMJobBless 是 Apple 官方的特权 helper 安装 API，但它的签名要求串（`SMPrivilegedExecutables` / `SMAuthorizedClients` + `-sectcreate` 嵌入 Info.plist/launchd plist）在新 macOS 上经常签名失败、调试困难。改用 **auth-install（osascript 提权 + launchctl bootstrap）**：跨版本最稳，逻辑透明，只在首次安装时弹一次管理员密码。若需要走 SMJobBless，工程里已保留 `-sectcreate` 所需的结构，可切换。

## 二进制内嵌

`build-openfortivpn.sh` 从源码编译 arm64 openfortivpn，把 OpenSSL 的 `libssl.3.dylib`/`libcrypto.3.dylib` 一并拷出，用 `install_name_tool` 把所有动态库引用改成 `@executable_path/...`，ad-hoc 重签。这样三件套（openfortivpn-arm64 + 2 dylib）**自包含、可任意目录运行**，整体拷进 `Contents/Resources/`。

## 代码结构

```
FortiBridge/FortiBridge/
├── FortiBridgeApp.swift        # @main，WindowGroup + Settings + MenuBarExtra
├── Models/VPNConfig.swift      # 配置模型 + toArguments/toXPCDict
├── Services/
│   ├── ConfigStore.swift       # 多配置持久化（Application Support）
│   ├── KeychainHelper.swift    # 密码存取
│   ├── VPNManager.swift        # XPC 连接 + 状态机 + 轮询
│   ├── HelperInstaller.swift   # osascript 安装/卸载 root helper
│   ├── BinaryLocator.swift     # 定位内嵌 openfortivpn
│   ├── LogStore.swift          # tail 日志文件
│   └── AutoStartService.swift  # SMAppService 登录项
├── Views/                      # ContentView/ConfigListView/ConfigDetailView/
│                               # ConfigEditorView/LogView/SettingsView/MenuBarView
└── XPC/VPNHelperProtocol.swift # 共享 XPC 协议（app + helper 都编译）

FortiBridge/FortiBridgeHelper/
├── main.swift                  # XPC listener + VPNController（Process 管理）
├── app.fortibridge.helper.plist# launchd daemon 定义
└── install-helper.sh           # root 安装脚本
```
