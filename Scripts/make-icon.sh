#!/usr/bin/env bash
# 把 Icon/icon.svg 渲染为全尺寸 PNG 并打包成 AppIcon.icns
set -euo pipefail
export PATH="/opt/homebrew/bin:$PATH"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
SVG="Icon/icon.svg"
ICONSET="Icon/icon.iconset"

command -v rsvg-convert >/dev/null 2>&1 || { echo "安装 librsvg..."; arch -arm64 /opt/homebrew/bin/brew install librsvg; }

rm -rf "$ICONSET"; mkdir -p "$ICONSET"
declare -A SIZES=(
  [16]=16 [32]=32 [64]=64 [128]=128 [256]=256 [512]=512 [1024]=1024
)
# iconset 需要的像素命名：base 与 @2x
render () { # size_px filename
  rsvg-convert -w "$1" -h "$1" "$SVG" -o "$ICONSET/$2"; echo "  $2 ($1 px)"; }

echo "渲染 PNG..."
render 16   icon_16x16.png
render 32   icon_16x16@2x.png
render 32   icon_32x32.png
render 64   icon_32x32@2x.png
render 128  icon_128x128.png
render 256  icon_128x128@2x.png
render 256  icon_256x256.png
render 512  icon_256x256@2x.png
render 512  icon_512x512.png
render 1024 icon_512x512@2x.png

echo "打包 .icns..."
iconutil -c icns "$ICONSET" -o Icon/AppIcon.icns
echo "✅ Icon/AppIcon.icns"
# 反向校验
iconutil -c iconset Icon/AppIcon.icns -o /tmp/_check.iconset >/dev/null 2>&1 && echo "✅ icns 校验通过" || echo "⚠️ icns 校验异常"
rm -rf /tmp/_check.iconset
