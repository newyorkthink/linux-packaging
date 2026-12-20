#!/bin/bash
set -Eeuo pipefail

# 本程序专属处理：上游用 pkexec 调用 create_ap，先隔离 GTK 环境和宿主授权程序。
unset LD_LIBRARY_PATH LD_PRELOAD GTK_PATH GTK_DATA_PREFIX GTK_EXE_PREFIX GTK_IM_MODULE_FILE
unset GIO_MODULE_DIR GSETTINGS_SCHEMA_DIR GDK_PIXBUF_MODULE_FILE GI_TYPELIB_PATH XDG_DATA_DIRS
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
umask 077
session="${WIHOTSPOT_SESSION:?缺少热点窗口会话}"

# 只接收上游写入的 MAC 列表内容，不向宿主的 /etc 写文件。
if [[ $# == 4 && $1 == -u && $2 == root && $3 == tee && $4 == /etc/hostapd/hostapd.accept ]]; then
  exec /usr/bin/tee "$session/macs"
fi

# 仅处理本程序请求的热点操作，拒绝执行任意外部命令。
if [[ $# -lt 4 || $1 != --user || $2 != root || $3 != create_ap ]]; then
  echo 'ERROR: Unsupported hotspot authorization request.' >&2
  exit 1
fi
shift 3

# GUI 分两次请求保存和启动。用私有会话文件传递原始参数，保留空密码和 SSID 中的空格。
if [[ ${5:-} == --mkconfig && ${6:-} == /etc/create_ap.conf ]]; then
  printf '%s\0' "$1" "$2" "$3" "$4" "${@:7}" > "$session/request.new"
  mv -fT -- "$session/request.new" "$session/request"
  exit 0
fi

# 本程序专属处理：将参数经标准输入交给独立挂载的后端，不把热点口令放入授权命令行。
case "$1" in
  --config)
    [[ ${2:-} == /etc/create_ap.conf && -s "$session/request" ]] || {
      echo 'ERROR: Enter the hotspot settings in this window before starting.' >&2
      exit 1
    }
    # 手动选择频段时，上游会在启动请求中再次指定相同的频段。
    shift 2
    if (( $# )); then
      [[ $# == 2 && $1 == --freq-band && ( $2 == 2.4 || $2 == 5 ) ]] || exit 1
    fi
    mapfile -d '' -t request < "$session/request"
    set -- start "${request[@]}"
    ;;
  --list-running|--stop|--list-clients) ;;
  *)
    # 兼容上游直接传入两个接口、SSID 和口令的启动方式。
    [[ $# == 4 ]] || exit 1
    set -- start "$@"
    ;;
esac

# 明确要求宿主提供系统授权程序，禁止把整个窗口改成 root 运行。
if [[ ! -x /usr/bin/pkexec || ! -x ${APPIMAGE:-} || ${APPIMAGE:-} != /* ]]; then
  echo 'ERROR: Start the original AppImage with system pkexec available.' >&2
  exit 1
fi

# MAC 列表只随本次请求传递，后端不会读取用户指定的文件路径。
macs=''
if [[ -f "$session/macs" ]]; then
  macs="$(< "$session/macs")"
fi
printf '%s\0' "$macs" "$@" | /usr/bin/pkexec --disable-internal-agent --user root "$APPIMAGE" --wihotspot-backend
