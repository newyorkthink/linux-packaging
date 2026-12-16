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
# 解包上游 AppImage，保留原有 AppRun、桌面入口、图标和 RunImage 根文件系统。
"$SCRIPT_DIR/../Common/archive/extract_appimage.sh" "$SCRIPT_DIR/source/virt-manager.AppImage" "$SCRIPT_DIR/source/extract"
# 本程序专属处理：uruntime 可将 squashfs-root 链接到解包目录内的 AppDir。
EXTRACTED="$(realpath -e -- "$SCRIPT_DIR/source/extract/squashfs-root")"
# 仅移动本次解包目录中的真实目录。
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
# 确认包内同时提供 SPICE 客户端库和 QEMU 显示模块。
if ! compgen -G 'AppDir/rootfs/usr/lib/libspice-client-gtk-3.0.so.*' >/dev/null || [[ ! -f AppDir/rootfs/usr/lib/qemu/ui-spice-core.so ]]; then
  echo "错误：上游运行环境缺少 SPICE 图形组件。" >&2
  exit 1
fi

# 本程序专属处理：保留上游 RunImage 入口，仅替换容器内自动运行的命令。
CONFIG=AppDir/config/Run.rcfg
# 上游改变入口后停止打包，避免无意中恢复默认系统连接。
grep -Fxq 'RIM_AUTORUN=virt-manager' "$CONFIG"
# 将用户会话入口安装到包内的可执行目录。
install -Dm755 "$SCRIPT_DIR/virt-manager-session.sh" AppDir/rootfs/usr/bin/virt-manager-session
# 使用包内主题和图标，在虚拟机及会话服务退出后释放运行环境。
sed -i -e 's/^RIM_AUTORUN=virt-manager$/RIM_AUTORUN=virt-manager-session/' -e 's/^RIM_SHARE_ICONS=.*/RIM_SHARE_ICONS=0/' -e 's/^RIM_SHARE_THEMES=.*/RIM_SHARE_THEMES=0/' "$CONFIG"
# 让 RunImage 等待包内进程结束。
printf '\nRIM_WAIT_RPIDS_EXIT=1\n' >> "$CONFIG"

# 把当前机器架构传给 quick-sharun。
export ARCH="$(uname -m)"
# 本程序专属处理：沿用上游应用名与启动优化，版本取自实际下载的文件名。
export VERSION
# 复用官方代码：指定应用名称。
export APPNAME=virt-manager
# 复用官方代码：启用启动优化。
export OPTIMIZE_LAUNCH=1
# 把 AppImage 写到脚本目录下的 dist。
export OUTPATH="$SCRIPT_DIR/dist"
# 固定最终 AppImage 的文件名。
export OUTNAME="virt-manager.AppImage"

# 把 AppDir 打成 AppImage。
quick-sharun --make-appimage

# 打包成功后用公共脚本记下版本。
"$SCRIPT_DIR/../Common/build/save_appimage_version.sh" "dist/virt-manager.AppImage" "$VERSION" dist/version.txt
