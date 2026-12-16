#!/usr/bin/env bash
# 本程序专属处理：在包内启动当前用户的 QEMU 会话。
set -Eeuo pipefail

# 拒绝以 root 身份运行，避免 libvirt 切换到系统实例。
if (( EUID == 0 )); then
  echo "请以普通用户身份运行 Virt Manager。" >&2
  exit 1
fi

# 在隔离 libvirt 套接字之前保留桌面会话原有的显示、总线和音频入口。
runtime="${XDG_RUNTIME_DIR:?缺少用户运行目录}"
if [[ "$runtime" != /* || ! -d "$runtime" || ! -O "$runtime" ]]; then
  echo "当前用户的运行目录不可用。" >&2
  exit 1
fi
# 本程序专属处理：为 GTK 3 指定包内输入模块，优先沿用桌面会话的选择。
export GTK_IM_MODULE_FILE=/usr/lib/gtk-3.0/3.0.0/immodules.cache
# 本程序专属处理：桌面没有指定 GTK 输入模块时，按 X11 输入法标识选择模块。
if [[ -z "${GTK_IM_MODULE:-}" ]]; then
  case "${XMODIFIERS:-}" in
    @im=fcitx*)
      # 本程序专属处理：Fcitx5 的 GTK 3 模块名为 fcitx。
      export GTK_IM_MODULE=fcitx
      ;;
    @im=ibus*)
      # 本程序专属处理：选择包内的 IBus 模块。
      export GTK_IM_MODULE=ibus
      ;;
  esac
fi
# 本程序专属处理：在切换用户配置目录和显示路径前读取当前桌面的 IBus 地址。
if [[ "${GTK_IM_MODULE:-}" == ibus && -z "${IBUS_ADDRESS:-}" ]]; then
  if address="$(/usr/bin/ibus address 2>/dev/null)" && [[ -n "$address" && "$address" != '(null)' ]]; then
    export IBUS_ADDRESS="$address"
  fi
fi
if [[ -n "${WAYLAND_DISPLAY:-}" && "$WAYLAND_DISPLAY" != /* ]]; then
  export WAYLAND_DISPLAY="$runtime/$WAYLAND_DISPLAY"
fi
if [[ -z "${DBUS_SESSION_BUS_ADDRESS:-}" && -S "$runtime/bus" ]]; then
  export DBUS_SESSION_BUS_ADDRESS="unix:path=$runtime/bus"
fi
if [[ -z "${PULSE_SERVER:-}" && -S "$runtime/pulse/native" ]]; then
  export PULSE_SERVER="unix:$runtime/pulse/native"
fi
# 保留用户已选择的 PipeWire 运行目录。
export PIPEWIRE_RUNTIME_DIR="${PIPEWIRE_RUNTIME_DIR:-$runtime}"

# 只在应用自己的目录中保存套接字、虚拟机定义、缓存和数据。
export XDG_RUNTIME_DIR="$runtime/virt-manager-appimage"
export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}/virt-manager-appimage"
export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}/virt-manager-appimage"
export XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}/virt-manager-appimage"
# 仅当前用户可以访问包内服务的运行目录。
(
  umask 077
  mkdir -p -- "$XDG_RUNTIME_DIR"
)
if [[ -L "$XDG_RUNTIME_DIR" || ! -O "$XDG_RUNTIME_DIR" || "$(stat -c %a -- "$XDG_RUNTIME_DIR")" != 700 ]]; then
  echo "包内 libvirt 运行目录的归属或权限不正确。" >&2
  exit 1
fi

# 单独保存连接列表，不自动加载宿主已有的系统连接。
export GSETTINGS_BACKEND=keyfile
# 本程序专属处理：统一使用包内 GTK 3 自带的 Adwaita 深色主题。
export GTK_THEME=Adwaita:dark

# 本程序专属处理：管理命令和图形界面共用包内会话。只查看帮助或版本时无需启动服务。
entry=$1
shift
case "$entry" in
  virsh|virt-install|virt-clone|virt-xml)
    export LIBVIRT_DEFAULT_URI=qemu:///session
    case "${1-}" in
      -h|--help|--version) exec "/usr/bin/$entry" "$@" ;;
    esac
    ;;
  virt-manager) ;;
  *)
    echo "不支持的管理命令。" >&2
    exit 1
    ;;
esac

# 只核对包内已有的 QEMU 会话，禁止探测命令另行启动服务。
session_ready() {
  [[ -S "$XDG_RUNTIME_DIR/libvirt/virtqemud-sock" ]] &&
    LIBVIRT_AUTOSTART=0 /usr/bin/virsh --connect qemu:///session uri >/dev/null 2>&1
}

# 本程序专属处理：已有会话可用时直接复用，只有图形入口需要等待自己启动的服务退出。
daemon_pid=
if ! session_ready; then
  if [[ "$entry" == virt-manager ]]; then
    # 会话空闲且没有活动虚拟机时，由 libvirt 自行退出。
    /usr/bin/virtqemud --timeout 30 &
    daemon_pid=$!
  else
    # 本程序专属处理：让服务脱离命令行的输入输出，避免管道等待服务退出。
    /usr/bin/virtqemud --daemon --timeout 30
  fi
  # 等待服务接受实际连接，不能只根据套接字文件是否存在判断。
  for ((attempt = 0; attempt < 100; attempt++)); do
    if session_ready; then
      break
    fi
    sleep 0.1
  done
  if (( attempt == 100 )); then
    echo "包内 libvirt 用户会话未就绪，请查看 virtqemud 的报错。" >&2
    exit 1
  fi
fi

# 本程序专属处理：直接执行管理命令，把参数、输出和退出状态交给调用者。
if [[ "$entry" != virt-manager ]]; then
  exec "/usr/bin/$entry" "$@"
fi

# 本程序专属处理：关闭 SPICE 对键盘和鼠标的自动独占，保留宿主机快捷键。
export SPICE_NOGRAB=1
# 在同一环境启动管理界面，保留用户传入的参数。
status=0
/usr/bin/virt-manager --no-fork --connect qemu:///session "$@" || status=$?
# 关闭管理窗口后保留当前实例的运行环境，直到 libvirt 允许服务正常退出。
if [[ -n "$daemon_pid" ]]; then
  wait "$daemon_pid" || status=$?
fi
exit "$status"
