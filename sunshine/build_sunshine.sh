#!/usr/bin/env bash

# 命令失败、用了没定义的变量，或管道里任一命令失败，就退出。
set -Eeuo pipefail

# 切到脚本所在目录，后面的 AppDir 和 dist 都写在这里。
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# 打包工具。GTK、输入法不要塞进这一行。
"$SCRIPT_DIR/../Common/arch/install_packages.sh" --base
# 本程序专属处理：安装运行依赖及音视频硬件加速包。
"$SCRIPT_DIR/../Common/arch/install_packages.sh" xorg-server xorg-server-common libayatana-appindicator libcap libevdev libmfx intel-media-sdk libnotify pipewire libpulse libva libx11 libxcb libxfixes libxrandr libxtst miniupnpc numactl opus systemd vulkan-icd-loader libva-mesa-driver xorg-server-xvfb fauxput-bin icu76 intel-media-driver libva-intel-driver xdg-desktop-portal-wlr alsa-lib alsa-plugins alsa-utils libpipewire cuda xcb-util-wm gvfs librsvg

# 清掉上次的打包目录。
"$SCRIPT_DIR/../Common/build/prepare_x86_64_workspace.sh" "$SCRIPT_DIR" --skip-create AppDir dist work

# 本程序专属处理：从归档 Release 下载并校验固定版本官方 Arch 包。
"$SCRIPT_DIR/../Common/github/download_tagged_release_asset.sh" --sha256 2d7be01ffde6fb346c86f102edb5158b513db5f194c0481cd5e782cadafd9c3c newyorkthink/linux-packaging original-package-archive sunshine-2025.924.154138.pkg.tar.zst work/sunshine-2025.924.154138.pkg.tar.zst

# 本程序专属处理：校验包元数据并安装固定的本地 Arch 包。
"$SCRIPT_DIR/../Common/arch/install_packages.sh" --local-package work/sunshine-2025.924.154138.pkg.tar.zst 2d7be01ffde6fb346c86f102edb5158b513db5f194c0481cd5e782cadafd9c3c sunshine x86_64 2025.924.154138 >/dev/null


# 把当前机器架构传给 quick-sharun。
export ARCH="$(uname -m)"
# 包里的真实程序名。
export MAIN_BIN=sunshine
# 使用系统里装好的图标。
export ICON="/usr/share/icons/hicolor/scalable/apps/sunshine.svg"
# 使用系统里装好的桌面入口文件。
export DESKTOP="/usr/share/applications/dev.lizardbyte.app.Sunshine.desktop"
# 把 AppImage 写到脚本目录下的 dist。
export OUTPATH="$SCRIPT_DIR/dist"
# 固定最终 AppImage 的文件名。
export OUTNAME="sunshine.AppImage"

# 读取本次打包使用的版本。
VERSION="$("$SCRIPT_DIR/../Common/build/read_app_version.sh" pacman "sunshine")"

# 收集程序及其运行依赖。
quick-sharun /usr/bin/sunshine

# 把 AppDir 打成 AppImage。
quick-sharun --make-appimage

# 打包成功后用公共脚本记下版本。
"$SCRIPT_DIR/../Common/build/save_appimage_version.sh" "dist/sunshine.AppImage" "$VERSION" dist/version.txt
