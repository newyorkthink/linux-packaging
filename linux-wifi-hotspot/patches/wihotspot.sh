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

# 本程序专属处理：只有普通用户可以初始化个人配置，已有文件不覆盖。
umask 077
[[ ${HOME:-} == /* && -r "$runtime/gui-paths.so" ]] || exit 1
config_dir="$HOME/.config/linux-wifi-hotspot"
[[ ! -L "$config_dir" ]] || exit 1
mkdir -p -- "$config_dir"
[[ -O "$config_dir" ]] || exit 1
chmod 700 -- "$config_dir"

init_file() (
  local target="$config_dir/$1" tmp
  if [[ ! -e "$target" && ! -L "$target" ]]; then
    tmp="$(mktemp "$config_dir/.${1}.XXXXXXXX")"
    trap 'rm -f -- "$tmp"' EXIT
    if [[ $1 == create_ap.conf ]]; then
      # 白名单使用固定的文件名作为 GUI 请求标识，用户路径由普通用户入口解析。
      sed 's|^MAC_FILTER_ACCEPT=.*|MAC_FILTER_ACCEPT=hostapd.accept|' "$root/etc/create_ap.conf" > "$tmp"
    fi
    # 多个窗口同时首次启动时，只保留最先发布的完整文件。
    ln -T -- "$tmp" "$target" || [[ -f "$target" ]]
    rm -f -- "$tmp"
    trap - EXIT
  fi
  [[ -f "$target" && ! -L "$target" && -O "$target" ]] || exit 1
  chmod 600 -- "$target"
)
init_file create_ap.conf
init_file hostapd.accept

# 上游配置读取器最多接收 64 个值，每个值占用 100 字节（含终止符）。
# 拒绝把外部文件路径交给 GUI 的白名单读写入口。
if ! LC_ALL=C awk '
  /^#/ || /^$/ { next }
  !/^[A-Z0-9_]+=/ || ++count > 64 || length($0) - index($0, "=") >= 100 { exit 1 }
  /^MAC_FILTER_ACCEPT=/ {
    if ($0 != "MAC_FILTER_ACCEPT=hostapd.accept") exit 1
    found++
  }
  END { if (found != 1) exit 1 }
' "$config_dir/create_ap.conf"; then
  echo '热点配置格式无效，请检查个人配置文件。' >&2
  exit 1
fi

# 仅为这次窗口会话保留输入法缓存、二维码和待启动的热点参数。
WIHOTSPOT_SESSION="$(mktemp -d "${XDG_RUNTIME_DIR:-/tmp}/wihotspot.XXXXXXXX")"
export WIHOTSPOT_SESSION

# 退出时只移除本次会话生成的文件。
cleanup() {
  rm -f -- "$WIHOTSPOT_SESSION"/{immodules.cache,request,request.new,macs,wihotspot_qr.png}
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
