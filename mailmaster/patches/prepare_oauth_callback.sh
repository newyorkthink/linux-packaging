#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
APP_BIN="$(cd -- "$1" && pwd)"
WORK_DIR="$(cd -- "$2" && pwd)"
CORE="$APP_BIN/libmastercore.so"
ORIGINAL='cef_string_utf16_to_utf8'

# 上游更换接口时保留原程序，等待重新核对 OAuth 回调转换入口。
if ! nm -D --undefined-only "$CORE" | awk -v symbol="$ORIGINAL" '$NF == symbol { found = 1 } END { exit !found }'; then
  echo "MailMaster：未找到原 CEF 字符串转换接口，跳过 OAuth 回调参数规范化补丁。" >&2
  exit 0
fi

# 仅导出专属兼容入口，避免暴露内部辅助函数。
printf '%s %s\n' "$ORIGINAL" mailmaster_cef_string_utf16_to_utf8 > "$WORK_DIR/oauth-symbols.map"
printf '%s\n' '{ global: mailmaster_cef_string_utf16_to_utf8; local: *; };' > "$WORK_DIR/oauth-exports.map"

# 编译 OAuth 回调兼容层并链接 DEB 自带的 libcef.so。
gcc -std=c11 -O2 -shared -fPIC -fvisibility=default "$SCRIPT_DIR/oauth-callback.c" -L"$APP_BIN" -Wl,-rpath-link,"$APP_BIN" -Wl,-z,defs -Wl,--allow-shlib-undefined -Wl,--version-script,"$WORK_DIR/oauth-exports.map" -Wl,-soname,libmailmaster-oauth.so -l:libcef.so -o "$APP_BIN/lib/libmailmaster-oauth.so"

# 只改 AppDir 内 libmastercore 的导入符号，不设置全局预加载。
patchelf --rename-dynamic-symbols "$WORK_DIR/oauth-symbols.map" --add-needed libmailmaster-oauth.so "$CORE"
