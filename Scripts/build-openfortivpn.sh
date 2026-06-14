#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"; cd "$ROOT"
VENDOR=Vendor; SRC="$VENDOR/openfortivpn"; OUT="$VENDOR/bin"
export PATH="/opt/homebrew/bin:$PATH"
export ACLOCAL_PATH="/opt/homebrew/share/aclocal:${ACLOCAL_PATH:-}"
echo "=== 工具链 ==="
for dep in automake libtool autoconf pkg-config; do
  command -v "$dep" >/dev/null 2>&1 || arch -arm64 /opt/homebrew/bin/brew install "$dep"
done
OPENSSL_DIR="/opt/homebrew/opt/openssl@3"; [ -d "$OPENSSL_DIR" ] || OPENSSL_DIR="$(arch -arm64 /opt/homebrew/bin/brew --prefix openssl@3)"
export PKG_CONFIG_PATH="$OPENSSL_DIR/lib/pkgconfig:${PKG_CONFIG_PATH:-}"
echo "=== clone ==="
mkdir -p "$VENDOR"
[ -d "$SRC/.git" ] || git clone --depth 1 https://github.com/adrienverge/openfortivpn.git "$SRC"
echo "=== autogen ==="
cd "$SRC"; [ -f configure ] || ./autogen.sh
echo "=== configure (arm64) ==="
# --sysconfdir=/etc：避免把构建机的绝对路径编进二进制的默认 config 路径（脱敏）
CFLAGS="-arch arm64 -O2 -I$OPENSSL_DIR/include" LDFLAGS="-arch arm64 -L$OPENSSL_DIR/lib" \
  ./configure --prefix="$ROOT/$VENDOR/openfortivpn-build" --sysconfdir=/etc 2>&1 | tail -6
echo "=== make ==="
make CFLAGS="-arch arm64 -O2 -I$OPENSSL_DIR/include" LDFLAGS="-arch arm64 -L$OPENSSL_DIR/lib" -j"$(sysctl -n hw.ncpu)" 2>&1 | tail -6
echo "=== 收集 + 重定位 dylib (@executable_path) + ad-hoc 签名 ==="
rm -rf "$OUT"; mkdir -p "$OUT"
cp "$SRC/openfortivpn" "$OUT/openfortivpn-arm64"
cp "$OPENSSL_DIR/lib/libssl.3.dylib" "$OUT/"
cp "$OPENSSL_DIR/lib/libcrypto.3.dylib" "$OUT/"
cd "$OUT"
install_name_tool -change "$OPENSSL_DIR/lib/libssl.3.dylib" @executable_path/libssl.3.dylib openfortivpn-arm64
install_name_tool -change "$OPENSSL_DIR/lib/libcrypto.3.dylib" @executable_path/libcrypto.3.dylib openfortivpn-arm64
install_name_tool -id @executable_path/libssl.3.dylib libssl.3.dylib
install_name_tool -id @executable_path/libcrypto.3.dylib libcrypto.3.dylib
CRYPTO_OLD=$(otool -L libssl.3.dylib | grep libcrypto | grep -v executable | awk '{print $1}')
[ -n "$CRYPTO_OLD" ] && install_name_tool -change "$CRYPTO_OLD" @executable_path/libcrypto.3.dylib libssl.3.dylib
codesign --force --sign - --timestamp=none openfortivpn-arm64 libssl.3.dylib libcrypto.3.dylib
chmod +x openfortivpn-arm64
./openfortivpn-arm64 --version
echo "BUILD_OK $OUT (self-contained)"
