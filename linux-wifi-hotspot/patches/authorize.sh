#!/bin/bash
set -Eeuo pipefail

# 本程序专属处理：上游用 pkexec 调用 create_ap，先隔离 GTK 环境和宿主授权程序。
unset LD_LIBRARY_PATH LD_PRELOAD GTK_PATH GTK_DATA_PREFIX GTK_EXE_PREFIX GTK_IM_MODULE_FILE
unset GIO_MODULE_DIR GSETTINGS_SCHEMA_DIR GDK_PIXBUF_MODULE_FILE GI_TYPELIB_PATH XDG_DATA_DIRS
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
umask 077
session="${WIHOTSPOT_SESSION:?缺少热点窗口会话}"
config_dir="${HOME:?缺少用户主目录}/.config/linux-wifi-hotspot"
[[ $EUID != 0 && -d "$config_dir" && ! -L "$config_dir" && -O "$config_dir" ]] || exit 1

# 本程序专属处理：同目录写完再替换，避免多窗口读到半份配置。
save_private() (
  local name="$1" tmp
  shift
  tmp="$(mktemp "$config_dir/.${name}.XXXXXXXX")"
  trap 'rm -f -- "$tmp"' EXIT
  "$@" > "$tmp"
  chmod 600 -- "$tmp"
  mv -fT -- "$tmp" "$config_dir/$name"
  trap - EXIT
)

# 只接收上游写入的 MAC 列表内容，不向宿主的 /etc 写文件。
if [[ $# == 4 && $1 == -u && $2 == root && $3 == tee && $4 == hostapd.accept ]]; then
  rm -f -- "$session/macs"
  macs="$(cat)"
  while IFS= read -r address; do
    [[ $address =~ ^([[:xdigit:]]{2}:){5}[[:xdigit:]]{2}$ ]] || exit 1
  done <<< "$macs"
  # 与上游 GUI 的列表缓冲区大小一致，另留一个字节存放终止符。
  (( ${#macs} + 1 < 2048 )) || exit 1
  save_private hostapd.accept cat <<< "$macs"
  printf '%s\n' "$macs" > "$session/macs"
  exit 0
fi

# 本程序专属处理：仅保存界面实际支持的字段。未选中的开关恢复默认值，
# 其他字段保留原文，任何配置行都不作为 Shell 代码执行。
save_settings() {
  local LC_ALL=C line key value
  local -A settings=(
    [WIFI_IFACE]="$1" [INTERNET_IFACE]="$2" [SSID]="$3" [PASSPHRASE]="$4"
    [FREQ_BAND]=default [CHANNEL]=default [NEW_MACADDR]='' [GATEWAY]=''
    [MAC_FILTER]=0 [HIDDEN]=0 [NO_VIRT]=0 [USE_PSK]=0 [NO_HAVEGED]=0
    [IEEE80211N]=0 [IEEE80211AC]=0 [IEEE80211AX]=0
  )
  shift 4
  while (( $# )); do
    case "$1" in
      --hidden) settings[HIDDEN]=1 ;;
      --no-virt) settings[NO_VIRT]=1 ;;
      --psk) settings[USE_PSK]=1 ;;
      --no-haveged) settings[NO_HAVEGED]=1 ;;
      --ieee80211n) settings[IEEE80211N]=1 ;;
      --ieee80211ac) settings[IEEE80211AC]=1 ;;
      --ieee80211ax) settings[IEEE80211AX]=1 ;;
      --mac-filter)
        [[ -s "$session/macs" ]] || return 1
        settings[MAC_FILTER]=1
        if [[ ${2:-} == 1 ]]; then
          shift
        fi
        ;;
      -c|--freq-band|--mac|-g)
        (( $# >= 2 )) || return 1
        case "$1" in
          -c) settings[CHANNEL]="$2" ;;
          --freq-band) settings[FREQ_BAND]="$2" ;;
          --mac) settings[NEW_MACADDR]="$2" ;;
          -g) settings[GATEWAY]="$2" ;;
        esac
        shift
        ;;
      *) return 1 ;;
    esac
    shift
  done
  if [[ -z ${settings[GATEWAY]} ]]; then
    settings[GATEWAY]="$(sed -n 's/^GATEWAY=//p' "$APPDIR/etc/create_ap.conf")"
  fi
  for value in "${settings[@]}"; do
    [[ ${#value} -lt 100 && $value != *[$'\n\r']* ]] || return 1
  done
  # 保留上游配置的字段顺序，补上默认文件中没有的频段等字段。
  while IFS= read -r line || [[ -n $line ]]; do
    key="${line%%=*}"
    if [[ $key =~ ^[A-Z0-9_]+$ && -v settings[$key] ]]; then
      printf '%s=%s\n' "$key" "${settings[$key]}"
      unset 'settings[$key]'
    else
      printf '%s\n' "$line"
    fi
  done < "$config_dir/create_ap.conf"
  for key in "${!settings[@]}"; do
    printf '%s=%s\n' "$key" "${settings[$key]}"
  done
}

# 仅处理本程序请求的热点操作，拒绝执行任意外部命令。
if [[ $# -lt 4 || $1 != --user || $2 != root || $3 != create_ap ]]; then
  echo 'ERROR: Unsupported hotspot authorization request.' >&2
  exit 1
fi
shift 3

# GUI 分两次请求保存和启动。用私有会话文件传递原始参数，保留空密码和 SSID 中的空格。
if [[ ${5:-} == --mkconfig && ${6:-} == /etc/create_ap.conf ]]; then
  printf '%s\0' "$1" "$2" "$3" "$4" "${@:7}" > "$session/request.new"
  save_private create_ap.conf save_settings "$1" "$2" "$3" "$4" "${@:7}"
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
