# 排错

## 连接失败 / 一直 "连接中"

1. 看实时日志（app 底部）——openfortivpn 的原始输出会告诉你原因。
2. 常见：host/port 错、用户名/密码错、证书不信任。
3. **证书不信任**：openfortivpn 默认会校验网关证书，不信任会报 `WARNING: certificate verification failed` 并退出。把日志里的证书指纹（一段 40 位 hex）填进配置的「受信证书指纹 --trusted-cert」即可固定信任。

## Helper 没装上 / "helper 连接失败"

- 首次连接会弹管理员密码框；如果取消了，Helper 没装。
- 去「设置 → Helper → 重新安装」重试。
- 手动检查：
  ```bash
  ls -l /Library/PrivilegedHelperTools/app.fortibridge.helper
  launchctl print system/app.fortibridge.helper | head
  ```
- 重装：
  ```bash
  sudo launchctl bootout system/app.fortibridge.helper
  sudo rm -f /Library/PrivilegedHelperTools/app.fortibridge.helper /Library/LaunchDaemons/app.fortibridge.helper.plist
  # 然后在 app 里重新连接（会重装）
  ```
- 日志：`/tmp/app.fortibridge.helper.log`（VPN 输出）和 `/tmp/app.fortibridge.helper.daemon.log`（helper 自身 stderr）。

## pppd 报错

- openfortivpn 依赖系统 `/usr/sbin/pppd`。确认存在：`ls -l /usr/sbin/pppd`。
- pppd 需要 root（Helper 已是 root，正常无需额外操作）。
- 报 `pppd: Could not determine local IP` / 路由相关：检查 `--set-routes` / `--set-dns` 开关，或开 `--half-internet-routes`。

## "找不到内嵌 openfortivpn 二进制"

app 在 `Contents/Resources/openfortivpn-arm64` 找二进制。如果你从源码重新构建，确认 `build-app.sh` 的装配步骤把 Vendor/bin 的产物拷进了 Resources（脚本已自动处理）。

## 签名 / "已损坏，无法打开"

- 本仓库默认 **ad-hoc 签名**（本地可跑）。从下载/拷贝来的版本被 Gatekeeper 拦截时：
  ```bash
  xattr -dr com.apple.quarantine /path/to/FortiBridge.app
  ```
- 要分发，用 Developer ID 重签：
  ```bash
  SIGN_IDENTITY="Developer ID Application: YOUR NAME (TEAMID)" bash Scripts/build-app.sh
  ```
  并配合 `xcrun notarytool submit ... --keychain-profile ...` 做公证（可选）。

## brew 在 Rosetta 下报错

若终端进程是 x86_64（Rosetta），`brew install` 到 `/opt/homebrew` 会失败。用 `arch -arm64 /opt/homebrew/bin/brew install ...` 强制原生。构建脚本已处理。

## 清理重建

```bash
rm -rf build/ FortiBridge.xcodeproj Vendor/openfortivpn Vendor/bin
bash Scripts/build-openfortivpn.sh
bash Scripts/build-app.sh
```
