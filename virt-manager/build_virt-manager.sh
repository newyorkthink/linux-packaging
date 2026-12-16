#!/usr/bin/env bash

# 命令失败、用了没定义的变量，或管道里任一命令失败，就退出。
set -Eeuo pipefail

# 切到脚本所在目录，后面的 AppDir 和 dist 都写在这里。
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# 打包工具。GTK、输入法不要塞进这一行。
"$SCRIPT_DIR/../Common/arch/install_packages.sh" --base

# 清掉上次的打包目录。
"$SCRIPT_DIR/../Common/build/prepare_x86_64_workspace.sh" "$SCRIPT_DIR" --skip-create AppDir dist source

# 本程序专属处理：从同一次正式发布取得完整运行环境和资产版本。
VERSION="$("$SCRIPT_DIR/../Common/github/download_tagged_release_asset.sh" --latest pkgforge-dev/virt-manager-AppImage 'virt-manager-{version}-anylinux-x86_64.AppImage' "$SCRIPT_DIR/source/virt-manager.AppImage")"
# 本程序专属处理：解包上游 AppImage，保留原有 AppRun、桌面入口、图标和 RunImage 根文件系统。
"$SCRIPT_DIR/../Common/archive/extract_appimage.sh" "$SCRIPT_DIR/source/virt-manager.AppImage" "$SCRIPT_DIR/source/extract"
# 本程序专属处理：uruntime 可将 squashfs-root 链接到解包目录内的 AppDir。
EXTRACTED="$(realpath -e -- "$SCRIPT_DIR/source/extract/squashfs-root")"
# 本程序专属处理：仅移动本次解包得到的 AppDir 或 squashfs-root 目录。
case "$EXTRACTED" in
  "$SCRIPT_DIR/source/extract/AppDir"|"$SCRIPT_DIR/source/extract/squashfs-root")
    mv -T -- "$EXTRACTED" "$SCRIPT_DIR/AppDir"
    ;;
  *)
    echo "错误：上游 AppImage 的解包目录不符合预期。" >&2
    exit 1
    ;;
esac

# 本程序专属处理：缺少图形界面、会话服务或虚拟化后端时，不能发布残缺的包。
for program in virt-manager virtqemud virtlogd virtstoraged virsh qemu-system-x86_64 qemu-img; do
  [[ -x "AppDir/rootfs/usr/bin/$program" ]] || {
    printf '错误：上游运行环境缺少 %s。\n' "$program" >&2
    exit 1
  }
done
# 本程序专属处理：确认包内同时提供 SPICE 客户端库和 QEMU 显示模块。
if ! compgen -G 'AppDir/rootfs/usr/lib/libspice-client-gtk-3.0.so.*' >/dev/null || [[ ! -f AppDir/rootfs/usr/lib/qemu/ui-spice-core.so ]]; then
  echo "错误：上游运行环境缺少 SPICE 图形组件。" >&2
  exit 1
fi

# 本程序专属处理：指定包内的 RunImage 启动配置文件。
CONFIG=AppDir/config/Run.rcfg
# 本程序专属处理：上游启动入口变更时停止打包，避免恢复默认的系统连接。
grep -Fxq 'RIM_AUTORUN=virt-manager' "$CONFIG"
# 本程序专属处理：将用户会话入口安装到包内的可执行目录。
install -Dm755 "$SCRIPT_DIR/virt-manager-session.sh" AppDir/rootfs/usr/bin/virt-manager-session
# 本程序专属处理：切换到用户会话入口，禁用宿主图标和主题共享。
sed -i -e 's/^RIM_AUTORUN=virt-manager$/RIM_AUTORUN=virt-manager-session/' -e 's/^RIM_SHARE_ICONS=.*/RIM_SHARE_ICONS=0/' -e 's/^RIM_SHARE_THEMES=.*/RIM_SHARE_THEMES=0/' "$CONFIG"
# 本程序专属处理：让 RunImage 等待包内进程结束。
printf '\nRIM_WAIT_RPIDS_EXIT=1\n' >> "$CONFIG"

# 把当前机器架构传给 quick-sharun。
export ARCH="$(uname -m)"
# 本程序专属处理：将从上游资产名取得的版本传给封装工具。
export VERSION
# 复用官方代码：指定应用名称。
export APPNAME=virt-manager
# 把 AppImage 写到脚本目录下的 dist。
export OUTPATH="$SCRIPT_DIR/dist"
# 固定最终 AppImage 的文件名。
export OUTNAME="virt-manager.AppImage"

# 把 AppDir 打成 AppImage。
quick-sharun --make-appimage

# 打包成功后用公共脚本记下版本。
"$SCRIPT_DIR/../Common/build/save_appimage_version.sh" "dist/virt-manager.AppImage" "$VERSION" dist/version.txt
