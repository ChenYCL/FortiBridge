#!/bin/bash
# 以 root 运行（经 osascript administrator privileges）。
# 参数 $1 = app bundle 绝对路径。把内嵌 helper 安装为 root LaunchDaemon。
# 资源在 app 内为平铺布局（Contents/Resources/）。
set -e
APP="$1"
SRC_HELPER="$APP/Contents/Resources/app.fortibridge.helper"
SRC_PLIST="$APP/Contents/Resources/app.fortibridge.helper.plist"
LABEL="app.fortibridge.helper"

install -d -m 755 /Library/PrivilegedHelperTools
launchctl bootout system/"$LABEL" 2>/dev/null || true
install -m 755 "$SRC_HELPER" /Library/PrivilegedHelperTools/app.fortibridge.helper
install -m 644 "$SRC_PLIST" /Library/LaunchDaemons/app.fortibridge.helper.plist
launchctl bootstrap system /Library/LaunchDaemons/app.fortibridge.helper.plist
launchctl enable system/"$LABEL"
launchctl kickstart -k system/"$LABEL"
echo "helper-installed"
