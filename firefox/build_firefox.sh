#!/usr/bin/env bash

# 命令失败、用了没定义的变量，或管道里任一命令失败，就退出。
set -Eeuo pipefail

# 切到脚本所在目录，后面的 AppDir 和 dist 都写在这里。
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# 打包工具。GTK、输入法不要塞进这一行。
"$SCRIPT_DIR/../Common/arch/install_packages.sh" --base
# 安装官方软件包及运行依赖。
"$SCRIPT_DIR/../Common/arch/install_packages.sh" "firefox" fcitx5-gtk libcanberra mesa vulkan-icd-loader

# 清掉上次的打包目录。
"$SCRIPT_DIR/../Common/build/prepare_x86_64_workspace.sh" "$SCRIPT_DIR" --skip-create AppDir dist work
mkdir -p AppDir/bin


# 本程序专属处理：下载并校验官方英文正式版归档，记录同一版本号。
"$SCRIPT_DIR/../Common/download/download_json_checksum_asset.sh" "https://product-details.mozilla.org/1.0/firefox_versions.json" LATEST_FIREFOX_VERSION 'https://archive.mozilla.org/pub/firefox/releases/{version}/SHA256SUMS' 'linux-x86_64/en-US/firefox-{version}.tar.xz' work/firefox.tar.xz > work/source-version.txt

# 本程序专属处理：解包官方 tar.xz 归档。
"$SCRIPT_DIR/../Common/archive/extract_archive.sh" work/firefox.tar.xz work/unpacked

# 整个程序目录原样放进 AppDir/bin。
cp -a "work/unpacked/firefox/." AppDir/bin/

# 把当前机器架构传给 quick-sharun。
export ARCH="$(uname -m)"
# 成品里的应用名。
export APPNAME="Firefox"
# 包里的真实程序名。
export MAIN_BIN="firefox"
# 让窗口对上 desktop 里的 StartupWMClass。
export STARTUPWMCLASS="firefox"
# 使用系统里装好的图标。
export ICON="/usr/share/icons/hicolor/128x128/apps/firefox.png"
# 使用系统里装好的桌面入口文件。
export DESKTOP="/usr/share/applications/firefox.desktop"
# 把 AppImage 写到脚本目录下的 dist。
export OUTPATH="$SCRIPT_DIR/dist"
# 固定最终 AppImage 的文件名。
export OUTNAME="firefox.AppImage"
# 这是 GTK 3 程序。输入模块由 quick-sharun 自己收集。
export DEPLOY_GTK=1

# 复用官方代码：部署 OpenGL 和 Vulkan 运行依赖。
export DEPLOY_OPENGL=1
export DEPLOY_VULKAN=1

# 读取本次打包使用的版本。
VERSION="$("$SCRIPT_DIR/../Common/build/read_app_version.sh" text work/source-version.txt)"

# 本仓库兼容处理：仅在扫描时优先查找程序自带的库，同时指定两套 GTK 3 输入模块。
# 收集程序及其运行依赖。
LD_LIBRARY_PATH="$PWD/AppDir/bin" quick-sharun ./AppDir/bin/* /usr/lib/libavcodec.so* /usr/lib/libcanberra.so* /usr/lib/gtk-3.0/3.0.0/immodules/im-ibus.so /usr/lib/gtk-3.0/3.0.0/immodules/im-fcitx5.so

# 复用官方代码：按传统规则选择默认配置文件，避免挂载路径变化影响选择。
echo 'MOZ_LEGACY_PROFILES=1' >>./AppDir/.env

# 把 AppDir 打成 AppImage。
quick-sharun --make-appimage

# 打包成功后用公共脚本记下版本。
"$SCRIPT_DIR/../Common/build/save_appimage_version.sh" "dist/firefox.AppImage" "$VERSION" dist/version.txt
