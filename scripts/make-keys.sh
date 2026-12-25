#!/bin/bash
# 生成发布用的两把密钥，只做一次。它们只留在这台电脑上，不进仓库、不上传。
#   code.key + code.crt  给软件签名。签名一直不变，用户升级后就不用重新给权限
#   update.key           给更新说明签名。软件靠它确认新版真是你发的
set -euo pipefail
umask 077
DIR="${HOPCAT_KEYS:-$HOME/.config/hopcat-signing}"
if [[ -e "$DIR/code.key" || -e "$DIR/update.key" ]]; then echo "已经有密钥了：${DIR}（换掉会让所有用户都没法在线升级，所以不覆盖）"; exit 1; fi
mkdir -p "$DIR" && chmod 700 "$DIR"
CNF="$(mktemp)"; trap 'rm -f "$CNF"' EXIT
cat > "$CNF" <<'C'
[req]
distinguished_name=dn
x509_extensions=v3
prompt=no
[dn]
CN=HopCat Release Signing
[v3]
basicConstraints=critical,CA:false
keyUsage=critical,digitalSignature
extendedKeyUsage=critical,codeSigning
C
/usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 7300 -keyout "$DIR/code.key" -out "$DIR/code.crt" -config "$CNF" 2>/dev/null
swift "$(dirname "$0")/update-key.swift" new "$DIR/update.key"
chmod 600 "$DIR"/*
echo "好了，存在 ${DIR}。请备份这个文件夹：丢了就再也推不了在线升级。"
