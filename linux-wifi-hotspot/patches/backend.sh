#!/bin/bash
set -Eeuo pipefail

# 本程序专属处理：只允许系统授权后的进程进入，使用本次独立挂载中的程序。
[[ $EUID == 0 && ${PKEXEC_UID:-} =~ ^[1-9][0-9]*$ ]] || exit 1
unset LD_PRELOAD LD_LIBRARY_PATH GTK_PATH GIO_MODULE_DIR GSETTINGS_SCHEMA_DIR XDG_DATA_DIRS
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
root="$(cd -- "$(dirname -- "$0")/../../.." && pwd -P)"
export PATH="$root/usr/bin:$PATH"
backend="$root/usr/bin/create_ap"
umask 077

# 拒绝 GUI 不使用的命令、文件路径和未校验的网络参数。
invalid_request() {
  echo 'ERROR: Invalid hotspot request.' >&2
  exit 1
}

# 只识别由同一用户通过同一份 AppImage 启动的热点，排除系统服务和其他程序。
owns_hotspot() {
  local pid="$1"
  local -a argv
  [[ $pid =~ ^[1-9][0-9]*$ && -O /proc/$pid && -r /proc/$pid/cmdline ]] || return 1
  mapfile -d '' -t argv < "/proc/$pid/cmdline" || return 1
  [[ ${argv[1]:-} == /*/usr/bin/create_ap ]] || return 1
  grep -Fzxq -- "APPIMAGE=$APPIMAGE" "/proc/$pid/environ" || return 1
  grep -Fzxq -- "PKEXEC_UID=$PKEXEC_UID" "/proc/$pid/environ"
}

# 通过 NUL 分隔的参数表保留字段边界，不解析 Shell 命令。
mapfile -d '' -t request
(( ${#request[@]} >= 2 )) || invalid_request
macs="${request[0]}"
set -- "${request[@]:1}"
case "$1" in
  --list-running)
    (( $# == 1 )) || invalid_request
    "$backend" --list-running | while read -r pid interfaces; do
      if owns_hotspot "$pid"; then
        printf '%s %s\n' "$pid" "$interfaces"
      fi
    done
    exit 0
    ;;
  --stop|--list-clients)
    (( $# == 2 )) && owns_hotspot "$2" || invalid_request
    exec "$backend" "$1" "$2"
    ;;
  start)
    (( $# >= 5 )) || invalid_request
    shift
    ;;
  *) invalid_request ;;
esac

# 仅接受已经存在的网络接口，禁止把接口名解析为选项或路径。
for interface in "$1" "$2"; do
  [[ $interface =~ ^[[:alnum:]_][[:alnum:]_.-]{0,14}$ && -d /sys/class/net/$interface ]] || invalid_request
done
wifi="$1"
uplink="$2"
ssid="$3"
password="$4"
shift 4
[[ -n $ssid && $ssid != *[$'\n\r']* && $password != *[$'\n\r']* ]] || invalid_request

# 只接收上游窗口提供的选项，拒绝任意配置、日志路径和后台派生请求。
options=()
filter=0
while (( $# )); do
  case "$1" in
    --hidden|--no-virt|--psk|--no-haveged|--ieee80211n|--ieee80211ac|--ieee80211ax)
      options+=("$1")
      ;;
    --mac-filter)
      filter=1
      if [[ ${2:-} == 1 ]]; then
        shift
      fi
      ;;
    --freq-band|-c|--mac|-g)
      (( $# >= 2 )) || invalid_request
      case "$1" in
        --freq-band) [[ $2 == 2.4 || $2 == 5 ]] || invalid_request ;;
        -c) [[ $2 =~ ^[1-9][0-9]{0,2}$ ]] || invalid_request ;;
        --mac) [[ $2 =~ ^([[:xdigit:]]{2}:){5}[[:xdigit:]]{2}$ ]] || invalid_request ;;
        -g) [[ $2 =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]] || invalid_request ;;
      esac
      options+=("$1" "$2")
      shift
      ;;
    *) invalid_request ;;
  esac
  shift
done

# 仅在启用 MAC 过滤时为本次热点创建 root 私有列表，结束后移除。
if (( filter )); then
  allowlist="$(mktemp /run/wihotspot.XXXXXXXX)"
  trap 'rm -f -- "$allowlist"' EXIT
  while IFS= read -r address; do
    [[ $address =~ ^([[:xdigit:]]{2}:){5}[[:xdigit:]]{2}$ ]] || invalid_request
    printf '%s\n' "$address" >> "$allowlist"
  done <<< "$macs"
  options+=(--mac-filter --mac-filter-accept "$allowlist")
fi

# 上游使用 read 读取两行输入。转义反斜杠和空格，避免口令出现在后端命令行。
ssid="${ssid//\\/\\\\}"
password="${password//\\/\\\\}"
"$backend" "${options[@]}" -- "$wifi" "$uplink" <<< "${ssid// /\\ }"$'\n'"${password// /\\ }"
