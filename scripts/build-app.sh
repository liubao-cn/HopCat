#!/bin/bash
# 编译并打包成 dist/HopCat.app 和 dist/HopCat-<版本>.zip（同时支持 Apple 芯片和 Intel）
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION="$(cat VERSION)"
APP=dist/HopCat.app

for arch in arm64 x86_64; do
  swift build -c release --product HopCat --triple "$arch-apple-macosx14.0" --scratch-path ".build/$arch"
done

rm -rf dist && mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/zh-Hans.lproj" "$APP/Contents/Resources/en.lproj"
lipo -create .build/arm64/release/HopCat .build/x86_64/release/HopCat -output "$APP/Contents/MacOS/HopCat"
strip -rSTx "$APP/Contents/MacOS/HopCat" 2>/dev/null || true

ICON="$(mktemp -d)/HopCat.iconset" && mkdir -p "$ICON"
"$APP/Contents/MacOS/HopCat" --make-icon "$ICON"
iconutil -c icns "$ICON" -o "$APP/Contents/Resources/HopCat.icns"

sed "s/__VERSION__/$VERSION/g" scripts/Info.plist > "$APP/Contents/Info.plist"
echo '"CFBundleDisplayName" = "跳坞猫"; "CFBundleName" = "跳坞猫";' > "$APP/Contents/Resources/zh-Hans.lproj/InfoPlist.strings"
echo '"CFBundleDisplayName" = "HopCat"; "CFBundleName" = "HopCat";' > "$APP/Contents/Resources/en.lproj/InfoPlist.strings"
cp LICENSE "$APP/Contents/Resources/"
plutil -lint -s "$APP/Contents/Info.plist"

# 没有苹果开发者证书，用临时签名：能运行，但首次打开要手动放行，每次更新后要重新给一次权限
codesign --force --sign - "$APP"
codesign --verify --strict "$APP"
ditto -c -k --keepParent "$APP" "dist/HopCat-$VERSION.zip"
echo "好了：${APP}（$(lipo -archs "$APP/Contents/MacOS/HopCat")，$(du -sh "$APP" | cut -f1 | tr -d ' ')）"
