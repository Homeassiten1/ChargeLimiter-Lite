#!/bin/bash
# 把 third_party/GCDWebServer 编译成静态 GCDWebServers.framework（仅 arm64 / iphoneos），
# 输出到 /opt/framework/GCDWebServers.framework —— 与工程里 FRAMEWORK_SEARCH_PATHS 一致。
# 用法: ./scripts/build_gcdwebserver.sh [源码目录] [输出目录]
set -euo pipefail

SRC="${1:-$(cd "$(dirname "$0")/.." && pwd)/third_party/GCDWebServer}"
FW="${2:-/opt/framework/GCDWebServers.framework}"
BUILD="$(mktemp -d)"
trap 'rm -rf "$BUILD"' EXIT

SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
MIN_IOS="12.0"
CFLAGS=(
  -arch arm64
  -miphoneos-version-min=$MIN_IOS
  -isysroot "$SDK"
  -fobjc-arc
  -O2
  -fembed-bitcode-marker
  -I"$SRC/Core" -I"$SRC/Requests" -I"$SRC/Responses"
)

echo "== compiling GCDWebServer sources"
for f in "$SRC"/Core/*.m "$SRC"/Requests/*.m "$SRC"/Responses/*.m; do
  name="$(basename "$f" .m)"
  echo "   $name.m"
  xcrun --sdk iphoneos clang "${CFLAGS[@]}" -c "$f" -o "$BUILD/$name.o"
done

echo "== building static framework at $FW"
rm -rf "$FW"
mkdir -p "$FW/Headers" "$FW/Modules"
xcrun --sdk iphoneos libtool -static -o "$FW/GCDWebServers" "$BUILD"/*.o

cp "$SRC"/Core/*.h "$SRC"/Requests/*.h "$SRC"/Responses/*.h "$FW/Headers/"
cp "$SRC/GCDWebServers.h" "$FW/Headers/"

cat > "$FW/Modules/module.modulemap" <<'EOF'
framework module GCDWebServers {
  umbrella header "GCDWebServers.h"
  export *
  module * { export * }
}
EOF

cat > "$FW/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key>
	<string>en</string>
	<key>CFBundleExecutable</key>
	<string>GCDWebServers</string>
	<key>CFBundleIdentifier</key>
	<string>com.swisspol.GCDWebServers</string>
	<key>CFBundleInfoDictionaryVersion</key>
	<string>6.0</string>
	<key>CFBundleName</key>
	<string>GCDWebServers</string>
	<key>CFBundlePackageType</key>
	<string>FMWK</string>
	<key>CFBundleShortVersionString</key>
	<string>3.5.4</string>
	<key>CFBundleVersion</key>
	<string>3.5.4</string>
	<key>MinimumOSVersion</key>
	<string>12.0</string>
</dict>
</plist>
EOF

echo "== done"
ls -l "$FW"