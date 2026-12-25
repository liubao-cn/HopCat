#!/bin/bash
# 编译并打包（同时支持 Apple 芯片和 Intel），产物在 dist/：
#   HopCat.dmg  给人下载，双击打开后拖进「应用程序」
#   HopCat.zip  给在线升级用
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
cp -R Assets/Sounds "$APP/Contents/Resources/Sounds"
plutil -lint -s "$APP/Contents/Info.plist"

./scripts/sign.sh "$APP"
ditto -c -k --keepParent "$APP" dist/HopCat.zip

STAGE="$(mktemp -d)" && chmod 755 "$STAGE" && ditto "$APP" "$STAGE/HopCat.app" && ln -s /Applications "$STAGE/Applications" && cp scripts/dmg-help.txt "$STAGE/第一次打开被拦住怎么办.txt"
hdiutil create -quiet -volname "跳坞猫 HopCat $VERSION" -srcfolder "$STAGE" -fs HFS+ -format UDZO -ov dist/HopCat.dmg
echo "好了：${APP} ${VERSION}（$(lipo -archs "$APP/Contents/MacOS/HopCat")），安装包 $(du -h dist/HopCat.dmg | cut -f1 | tr -d ' ')"
