#!/usr/bin/env bash
# 本程序专属处理：仅为选用此入口的 VirtioFS 共享转换 Linux 普通用户的 UID 和 GID。
# 由包内 libvirt 用户会话调用。客户机与宿主机的用户和主组编号须分别相同。
set -Eeuo pipefail

# libvirt 在启动前单独查询能力，此时还没有传入用户映射。
if [[ $# == 1 && $1 == --print-capabilities ]]; then
  exec /usr/lib/virtiofsd "$@"
fi

# 拒绝不兼容的映射，避免在错误的身份下导出目录。
fail() {
  printf 'virtiofsd-user: %s\n' "$1" >&2
  exit 1
}

# libvirt 用有效 GID 生成映射。直接读取进程信息，无需在包内额外安装 id。
gid=
while read -r field _ effective _; do
  if [[ $field == Gid: ]]; then
    gid=$effective
    break
  fi
done < /proc/self/status
[[ $EUID != 0 && $gid =~ ^[1-9][0-9]*$ ]] || fail "用户和主组的编号均须大于零。"

# 只接受命名空间内的 0:0 到调用用户及其主组的两条单 ID 映射。
args=("$@")
uid_maps=0
gid_maps=0
for i in "${!args[@]}"; do
  case "${args[i]}" in
    "--uid-map=:0:$EUID:1:") ((++uid_maps)) ;;
    "--gid-map=:0:$gid:1:") ((++gid_maps)) ;;
    --sandbox)
      [[ ${args[i+1]-} == namespace ]] || fail "仅支持 namespace 沙箱。"
      ;;
    --sandbox=namespace|--posix-acl=never) ;;
    --uid-map*|--gid-map*|--translate-uid*|--translate-gid*|--sandbox=*|--posix-acl*|-o*)
      fail "用户映射、沙箱或 ACL 参数不兼容，请使用原有的 virtiofsd 入口。"
      ;;
  esac
done
(( uid_maps == 1 && gid_maps == 1 )) || fail "共享目录必须恰好有一条 UID 映射和一条 GID 映射。"

# 保留文件描述符、只读标志等原始参数。这里的 0 只代表命名空间内的身份。
exec /usr/lib/virtiofsd "$@" \
  "--translate-uid=map:$EUID:0:1" \
  "--translate-gid=map:$gid:0:1"
