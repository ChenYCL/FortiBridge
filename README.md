# FortiBridge 🦊

> 一个封装 [openfortivpn](https://github.com/adrienverge/openfortivpn) 的 macOS 原生客户端。
> 多配置管理 · 一键启停重启 · 实时日志 · 开机自启 · 可爱图标。

FortiBridge 把开源的 openfortivpn（Fortinet SSL VPN 客户端）封装进一个 SwiftUI 原生 macOS 应用：openfortivpn 二进制和 OpenSSL 依赖**全部内嵌进 .app**，无需 Homebrew/系统依赖；通过一个 root 特权 Helper（LaunchDaemon + XPC）以正确权限运行 openfortivpn（pppd/utun 需要 root）。

## ✨ 功能

- **多配置管理**：保存任意多个 FortiVPN 连接配置（host/port/user/cert/路由/DNS 等），自由切换活动配置
- **启 / 停 / 重启**：一键连接、断开、重连当前配置
- **实时日志**：捕获 openfortivpn 全部输出，支持搜索/级别高亮/自动滚动/导出
- **开机自启**：登录时自动启动（SMAppService 登录项），可选启动时自动连接
- **菜单栏 App**：状态图标 + 下拉快速连接/断开
- **密码安全**：密码存 Keychain，配置存 Application Support
- **可爱图标**：紫蓝渐变 + 友好盾牌狐狸吉祥物
- **自包含**：openfortivpn + OpenSSL dylib 全部打入 .app，复制即用

## 🏗 架构

```
┌─────────────────────────────┐         XPC (mach service)
│  FortiBridge.app (用户态)    │◄──────────────────────────────┐
│  SwiftUI · 配置/日志/菜单栏  │                                │
└──────────┬──────────────────┘                                │
           │ osascript admin（一次性安装）                      │
           ▼                                                    │
┌──────────────────────────────────────────────────────────────┴──┐
│  app.fortibridge.helper  (root LaunchDaemon)                      │
│  /Library/PrivilegedHelperTools/app.fortibridge.helper            │
│   └─ Process: openfortivpn host:port --username ...  (root)       │
│       └─ pppd / utun 隧道                                         │
└───────────────────────────────────────────────────────────────────┘
```

详见 [`docs/architecture.md`](docs/architecture.md)。

## 🔨 构建

**要求**：macOS 14+，Xcode 15+（本机验证：Xcode 26.3 / arm64），Homebrew。

```bash
# 1. 构建 openfortivpn（arm64 自包含二进制 + OpenSSL dylib）
bash Scripts/build-openfortivpn.sh      # → Vendor/bin/

# 2. 生成可爱图标（可选，已含产物）
bash Scripts/make-icon.sh               # → Icon/AppIcon.icns

# 3. 构建 app（xcodegen + xcodebuild + 装配 + 签名）
bash Scripts/build-app.sh               # → build/FortiBridge.app（ad-hoc 签名，本地可跑）

# 分发版（Developer ID 签名，交互式，会弹 keychain 授权）：
SIGN_IDENTITY="<你的 Developer ID 证书 SHA-1 或名称>" bash Scripts/build-app.sh
```

打开：`open build/FortiBridge.app`

## 📖 使用

1. 首次启动 FortiBridge，点 **+** 添加配置（填 host/port/用户名/密码，可选受信证书指纹）。
2. 点 **连接** —— 会弹一次管理员密码框，安装 root Helper（之后不再弹）。
3. 状态变绿即已连接；底部实时看 openfortivpn 日志。
4. 多配置在左侧列表切换；菜单栏图标可快速操作。
5. 「设置 → 通用」开启开机自启；编辑配置时勾选「启动时自动连接」。

## 🧩 关键依赖

| 组件 | 来源 | 说明 |
|---|---|---|
| openfortivpn | adrienverge/openfortivpn (v1.24.1) | C 源码本地编译为 arm64，内嵌进 app |
| OpenSSL | Homebrew openssl@3 | libssl/libcrypto dylib 内嵌，`@executable_path` 重定位 |
| pppd | 系统自带 `/usr/sbin/pppd` | openfortivpn PPP 隧道依赖（系统提供） |

## 📁 目录结构

```
openfortivpn/
├── Project.yml                 # XcodeGen 工程定义（app + helper 双 target）
├── FortiBridge/
│   ├── FortiBridge/            # app 源码（SwiftUI）
│   │   ├── Models/ Services/ Views/ XPC/
│   ├── FortiBridgeHelper/      # 特权 helper 源码（root XPC 服务）
│   └── Resources/              # 内嵌 openfortivpn + dylib + 图标 + helper 资源
├── Icon/                       # 可爱图标（SVG → icns）
├── Scripts/                    # build-openfortivpn.sh / make-icon.sh / build-app.sh
├── Vendor/                     # openfortivpn 源码 + 编译产物
└── build/FortiBridge.app       # 最终产物
```

## ⚠️ 排错

见 [`docs/troubleshooting.md`](docs/troubleshooting.md)（pppd 权限、Helper 安装、证书固定、连接失败等）。

## 📜 许可

**FortiBridge 以 [GNU GPL-3.0-or-later](LICENSE) 发布。**

原因：macOS 版把 [openfortivpn](https://github.com/adrienverge/openfortivpn)（GPL-3.0+）的二进制**内嵌进 `.app` 一起分发**，按 GPL 的 copyleft 要求，整个分发物必须同样采用 GPL-3.0。

- 项目自身代码（SwiftUI app + Electron Windows 版）：GPL-3.0-or-later
- 第三方组件许可详见 [`THIRD-PARTY-NOTICES.md`](THIRD-PARTY-NOTICES.md)：
  - openfortivpn — GPL-3.0+（© Adrien Vergé），含 OpenSSL 链接例外
  - OpenSSL — OpenSSL + SSLeay 双许可（见 [`LICENSE.OpenSSL`](LICENSE.OpenSSL)）
  - Electron — MIT
  - Fortinet FortiClient CLI（Windows 版调用）— Fortinet 专有，**不随本项目分发**，由用户自行安装

> Windows 版（Electron）不打包任何 GPL 二进制，而是调用用户自行安装的官方 `forticlientsslvpn_cli.exe`。
