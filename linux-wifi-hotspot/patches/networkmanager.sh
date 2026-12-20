#!/usr/bin/env bash

# 本程序专属处理：由包内 create_ap 加载。按接口保存本次创建的文件标识，
# 即使创建虚拟接口失败、上游已清空接口名，退出时仍能找到本次临时配置。
declare -A wihotspot_nm_files=()
wihotspot_nm_temp=

networkmanager_add_unmanaged() {
  local iface="$1" dir=/run/NetworkManager/conf.d name file
  [[ $iface =~ ^[[:alnum:]_][[:alnum:]_.-]{0,14}$ ]] || die "Invalid hotspot interface."
  name="90-wihotspot-$iface.conf"
  file="$dir/$name"
  [[ -z ${wihotspot_nm_files[$file]:-} ]] || return 0

  # 同名管理员配置优先，禁止写入、覆盖或删除其他实例的文件。
  [[ ! -e /etc/NetworkManager/conf.d/$name && ! -L /etc/NetworkManager/conf.d/$name ]] ||
    die "An administrator configuration already exists for $iface."
  [[ ! -L /run/NetworkManager && ! -L $dir ]] || die "Unexpected NetworkManager runtime directory."
  (
    umask 022
    mkdir -p -- "$dir"
  ) || die "Cannot create $dir."
  wihotspot_nm_temp=$(mktemp "$dir/.wihotspot.XXXXXXXX") || die "Cannot prepare $file."
  printf '[device-wihotspot-%s]\nmatch-device=interface-name:%s\nmanaged=0\n' "$iface" "$iface" > "$wihotspot_nm_temp" ||
    die "Cannot write $file."
  # 先登记临时文件的设备号与 inode，再用硬链接独占发布完整配置。
  wihotspot_nm_files[$file]=$(stat -c '%d:%i' -- "$wihotspot_nm_temp") || die "Cannot identify $file."
  ln -T -- "$wihotspot_nm_temp" "$file" || die "Cannot publish $file without overwriting an existing file."
  rm -f -- "$wihotspot_nm_temp" || die "Cannot release the temporary configuration."
  wihotspot_nm_temp=
  nmcli general reload conf || die "NetworkManager could not reload $file."
}

# 主配置和管理员规则的优先级可能更高。接口创建后核对实际状态，不强制改写管理策略。
networkmanager_wait_until_unmanaged() {
  local iface="$1" attempt status
  for ((attempt = 0; attempt < 10; attempt++)); do
    is_interface "$iface" || die "Hotspot interface $iface disappeared."
    status=$(nmcli -t -f DEVICE,STATE device status) || die "Cannot query NetworkManager."
    if grep -Fxq -- "$iface:unmanaged" <<< "$status"; then
      return 0
    fi
    sleep 1
  done
  die "NetworkManager did not report $iface as unmanaged."
}

# 本程序专属处理：上游清理接口后再撤销本实例的设备规则，已被替换的文件不动。
wihotspot_nm_cleanup() {
  local file identity changed=0
  if [[ -n $wihotspot_nm_temp ]]; then
    rm -f -- "$wihotspot_nm_temp"
  fi
  for file in "${!wihotspot_nm_files[@]}"; do
    [[ -f "$file" && ! -L "$file" ]] || continue
    identity=$(stat -c '%d:%i' -- "$file") || continue
    [[ $identity == "${wihotspot_nm_files[$file]}" ]] || continue
    if rm -- "$file"; then
      changed=1
    fi
  done
  if (( changed )); then
    nmcli general reload conf || echo 'ERROR: Failed to reload NetworkManager after hotspot cleanup.' >&2
  fi
}
