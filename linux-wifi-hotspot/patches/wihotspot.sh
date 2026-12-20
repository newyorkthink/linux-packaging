#!/bin/bash
set -Eeuo pipefail

# 本程序专属处理：从当前挂载点定位前后端，避免调用宿主的同名程序。
root="$(cd -- "$(dirname -- "$0")/../.." && pwd -P)"
runtime="$root/usr/lib/wihotspot"

# 系统授权后只进入热点后端，禁止以 root 身份启动图形界面。
if (( EUID == 0 )); then
  if [[ $# == 1 && $1 == --wihotspot-backend && ${PKEXEC_UID:-} =~ ^[1-9][0-9]*$ ]]; then
    exec "$runtime/backend"
  fi
  echo '请直接以普通用户身份启动 Linux WiFi Hotspot。' >&2
  exit 1
fi

# 仅为这次窗口会话保留输入法缓存和待启动的热点参数。
umask 077
WIHOTSPOT_SESSION="$(mktemp -d "${XDG_RUNTIME_DIR:-/tmp}/wihotspot.XXXXXXXX")"
export WIHOTSPOT_SESSION

# 退出时只移除本次会话生成的文件。
cleanup() {
  rm -f -- "$WIHOTSPOT_SESSION"/{immodules.cache,request,request.new,macs}
  rmdir -- "$WIHOTSPOT_SESSION"
}
trap cleanup EXIT

# 本程序专属处理：GTK 3 在本次挂载路径下加载随包提供的输入法模块。
modules="$root/usr/lib/gtk-3.0/3.0.0/immodules"
export GTK_IM_MODULE_FILE="$WIHOTSPOT_SESSION/immodules.cache"
sed "s|@IMMODULES@|$modules|g" "$runtime/immodules.cache" > "$GTK_IM_MODULE_FILE"
if [[ -z ${GTK_IM_MODULE:-} ]]; then
  case "${XMODIFIERS:-}" in
    *@im=fcitx*) export GTK_IM_MODULE=fcitx ;;
    *@im=ibus*) export GTK_IM_MODULE=ibus ;;
  esac
fi

# 使用 GTK 3 官方深色主题；只在本进程内选择热点授权入口。
export GTK_THEME=Adwaita:dark
export PATH="$runtime/gui:$root/usr/bin:/usr/sbin:/usr/bin:/sbin:/bin"

# 上游会在标准输出打印配置命令，避免将热点口令写入终端日志。
"$root/usr/bin/wihotspot-gui" "$@" > /dev/null
