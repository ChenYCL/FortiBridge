#!/usr/bin/env bash
# 构建 FortiBridge.app（app + helper，原生 arm64），装配，签名。
# 用法：SIGN_IDENTITY="<SHA1 or name>" bash Scripts/build-app.sh   # Developer ID 签名（交互式，需 keychain 授权）
#       bash Scripts/build-app.sh                                   # 默认 ad-hoc 签名（本地可跑）
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="/opt/homebrew/bin:$PATH"
PROJ=FortiBridge.xcodeproj; DDD=build/DerivedData
SIGN="${SIGN_IDENTITY:--}"   # 默认 ad-hoc

echo "=== [1/6] xcodegen ==="
rm -rf "$PROJ"; xcodegen generate >/dev/null && echo "  project generated"

echo "=== [2/6] build app (arm64) ==="
xcodebuild -project "$PROJ" -scheme FortiBridge -configuration Release -derivedDataPath "$DDD" \
  -arch arm64 \
  CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO \
  build >/dev/null && echo "  app built"

echo "=== [3/6] build helper (arm64) ==="
xcodebuild -project "$PROJ" -scheme FortiBridgeHelper -configuration Release -derivedDataPath "$DDD" \
  -arch arm64 \
  CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO \
  build >/dev/null && echo "  helper built"

APP="$DDD/Build/Products/Release/FortiBridge.app"
HELPER="$DDD/Build/Products/Release/app.fortibridge.helper"

echo "=== [4/6] 装配 helper 进 app Resources ==="
cp "$HELPER" "$APP/Contents/Resources/app.fortibridge.helper"
chmod 755 "$APP/Contents/Resources/app.fortibridge.helper"

echo "=== [5/6] 拷到 build/FortiBridge.app + 签名 ('$SIGN') ==="
rm -rf build/FortiBridge.app; cp -R "$APP" build/FortiBridge.app
codesign --force --deep --options runtime \
  --entitlements FortiBridge/FortiBridge/FortiBridge.entitlements \
  --sign "$SIGN" build/FortiBridge.app

echo "=== [6/6] 校验 ==="
codesign --verify --deep --strict build/FortiBridge.app && echo "  ✅ 签名校验通过"
echo "  main:   $(file -b build/FortiBridge.app/Contents/MacOS/FortiBridge | cut -d, -f1-2)"
echo "  helper: $(file -b build/FortiBridge.app/Contents/Resources/app.fortibridge.helper | cut -d, -f1-2)"
echo "BUILD_OK build/FortiBridge.app"
