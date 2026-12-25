#!/bin/bash
# 跑检查。只装了命令行工具（没装 Xcode）时，要手动指出 Testing 框架在哪。
set -euo pipefail
cd "$(dirname "$0")/.."
F=/Library/Developer/CommandLineTools/Library/Developer/Frameworks
if [[ "$(xcode-select -p)" == *CommandLineTools* && -d "$F/Testing.framework" ]]; then
  exec swift test -Xswiftc -F -Xswiftc "$F" -Xlinker -F -Xlinker "$F" -Xlinker -rpath -Xlinker "$F" "$@"
fi
exec swift test "$@"
