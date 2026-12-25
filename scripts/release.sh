#!/bin/bash
# 发布新版。先改好 VERSION 和 CHANGELOG.md，提交并推送，然后跑这一条。
# 会依次：跑检查 → 打包签名 → 给更新说明签名 → 传到 GitHub → 从外面下载一遍核对。
set -euo pipefail
cd "$(dirname "$0")/.."
REPO=liubao-cn/HopCat
VERSION="$(cat VERSION)"; TAG="v$VERSION"
KEYS="${HOPCAT_KEYS:-$HOME/.config/hopcat-signing}"
WEB="https://github.com/$REPO/releases"
stop() { echo "没有发布：$1"; exit 1; }

[[ -f "$KEYS/code.key" && -f "$KEYS/update.key" ]] || stop "这台电脑上没有发布密钥（${KEYS}）"
[[ -z "$(git status --porcelain)" ]] || stop "还有没提交的改动"
git fetch -q origin main --tags
[[ "$(git rev-parse HEAD)" == "$(git rev-parse origin/main)" ]] || stop "代码和 GitHub 上的 main 不一致，先推送"
git rev-parse -q --verify "refs/tags/$TAG" >/dev/null && stop "$TAG 已经发布过了，先改 VERSION"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
awk -v v="## $VERSION" '$0==v{on=1;next} /^## /{on=0} on' CHANGELOG.md | sed -e '/./,$!d' > "$TMP/notes.md"
[[ -s "$TMP/notes.md" ]] || stop "CHANGELOG.md 里没有 $VERSION 这一节"

./scripts/test.sh
./scripts/build-app.sh
codesign -d -r- dist/HopCat.app 2>/dev/null | grep -q "certificate leaf" || stop "没用上发布签名"

VERSION="$VERSION" URL="$WEB/download/$TAG/HopCat.zip" NOTES="$TMP/notes.md" python3 - > "$TMP/payload.json" <<'PY'
import hashlib, json, os
zip_ = open("dist/HopCat.zip", "rb").read()
bullets = [l for l in open(os.environ["NOTES"], encoding="utf-8").read().splitlines() if l.startswith("- ")]
print(json.dumps({"version": os.environ["VERSION"], "url": os.environ["URL"], "sha256": hashlib.sha256(zip_).hexdigest(), "size": len(zip_), "minimumSystem": "14.0", "notes": "\n".join(bullets)}, ensure_ascii=False))
PY
swift scripts/update-key.swift sign "$KEYS/update.key" "$TMP/payload.json" > dist/update.json
dist/HopCat.app/Contents/MacOS/HopCat --check-note dist/update.json || stop "更新说明的签名和软件里的公钥对不上"

# 先传成草稿，三个文件都齐了再公开，免得有人正好碰上半成品
{ cat "$TMP/notes.md"; printf '\n---\n\n下载 **HopCat.dmg**，打开后把小猫拖进「应用程序」。第一次打开会被系统拦住，按安装包里的说明放行一次。已经装过 1.1.0 以上版本的，在软件里点「升级」就行。\n'; } > "$TMP/body.md"
gh release create "$TAG" dist/HopCat.dmg dist/HopCat.zip dist/update.json --repo "$REPO" --target "$(git rev-parse HEAD)" --title "$VERSION" --notes-file "$TMP/body.md" --draft
gh release edit "$TAG" --repo "$REPO" --draft=false --latest
git fetch -q origin --tags

# 「最新版」的跳转在 GitHub 那边有几分钟缓存，耐心等它生效
echo "已经公开，等下载地址生效（最多 10 分钟）"
for i in $(seq 1 60); do curl -fsSL "$WEB/latest/download/update.json" -o "$TMP/live.json" 2>/dev/null && cmp -s "$TMP/live.json" dist/update.json && break; sleep 10; done
cmp "$TMP/live.json" dist/update.json || { echo "已经发布了，但在线升级还拿不到新版，过会儿去 $WEB 看看"; exit 1; }
curl -fsSL "$WEB/download/$TAG/HopCat.zip" | cmp - dist/HopCat.zip
curl -fsSL "$WEB/latest/download/HopCat.dmg" | cmp - dist/HopCat.dmg
echo "发布好了：$WEB/tag/$TAG"
