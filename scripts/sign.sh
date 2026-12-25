#!/bin/bash
# 给软件签名：sign.sh 某某.app
# 有发布密钥就用它，签名固定，升级后不用重新给权限；没有（别人自己编译、GitHub 上）就用临时签名。
set -euo pipefail
APP="$1"
KEYS="${HOPCAT_KEYS:-$HOME/.config/hopcat-signing}"
if [[ ! -f "$KEYS/code.key" ]]; then
  codesign --force --sign - "$APP" 2>/dev/null
  echo "用的是临时签名"
else
  # codesign 只认钥匙串，所以建一个临时的，用完就删，不碰登录钥匙串
  umask 077
  TMP="$(mktemp -d)"; KC="$TMP/sign.keychain-db"; PASS="$(uuidgen)"
  trap 'security delete-keychain "$KC" 2>/dev/null || true; rm -rf "$TMP"' EXIT
  /usr/bin/openssl pkcs12 -export -inkey "$KEYS/code.key" -in "$KEYS/code.crt" -out "$TMP/id.p12" -passout "pass:$PASS"
  security create-keychain -p "$PASS" "$KC"
  security unlock-keychain -p "$PASS" "$KC"
  security import "$TMP/id.p12" -k "$KC" -P "$PASS" -T /usr/bin/codesign >/dev/null
  security set-key-partition-list -S apple-tool:,apple: -s -k "$PASS" "$KC" >/dev/null
  ID="$(/usr/bin/openssl x509 -in "$KEYS/code.crt" -noout -fingerprint -sha1 | sed 's/.*=//; s/://g')"
  codesign --force --timestamp=none --keychain "$KC" --sign "$ID" "$APP" 2>/dev/null
  echo "用的是发布签名"
fi
codesign --verify --strict "$APP"
