#!/usr/bin/env bash

# 命令失败、用了没定义的变量，或管道里任一命令失败，就退出。
set -Eeuo pipefail

# 切到脚本所在目录，后面的 AppDir 和 dist 都写在这里。
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# 打包工具。GTK、输入法不要塞进这一行。
"$SCRIPT_DIR/../Common/arch/install_packages.sh" --base
# 安装官方软件包及运行依赖。
"$SCRIPT_DIR/../Common/arch/install_packages.sh" "wine-staging" wine-mono wine-gecko cabextract sdl2 pipewire-audio pipewire-jack harfbuzz gst-plugins-bad gst-plugins-base gst-plugins-base-libs gst-plugins-good gst-plugins-ugly gst-libav gstreamer vulkan-icd-loader 7zip ffmpeg mingw-w64-binutils zenity

# 清掉上次的打包目录。
"$SCRIPT_DIR/../Common/build/prepare_x86_64_workspace.sh" "$SCRIPT_DIR" --skip-create AppDir dist work

# 本程序专属处理：经公共下载入口取得固定提交的 Papirus wine.svg 图标，避免依赖系统未自带的图标文件。
"$SCRIPT_DIR/../Common/github/download_repository_file.sh" PapirusDevelopmentTeam/papirus-icon-theme bcf6aa9582f676e1c93d0022319e6055cd1f2de2 Papirus/64x64/apps/wine.svg work/wine.svg >/dev/null

# 把当前机器架构传给 quick-sharun。
export ARCH="$(uname -m)"
# 成品里的应用名。
export APPNAME="Wine Staging"
# 包里的真实程序名。
export MAIN_BIN="wine"
# 使用准备好的图标。
export ICON="$SCRIPT_DIR/work/wine.svg"
# 使用系统里装好的桌面入口文件。
export DESKTOP="/usr/share/applications/wine.desktop"
# 把 AppImage 写到脚本目录下的 dist。
export OUTPATH="$SCRIPT_DIR/dist"
# 固定最终 AppImage 的文件名。
export OUTNAME="wine.AppImage"
# 复用官方代码：启用图形、音频和多媒体运行库部署。
export DEPLOY_SDL=1
export DEPLOY_PIPEWIRE=1
export DEPLOY_GSTREAMER=1
export DEPLOY_VULKAN=1
export DEPLOY_OPENGL=1

# 读取本次打包使用的版本。
VERSION="$("$SCRIPT_DIR/../Common/build/read_app_version.sh" pacman "wine-staging")"

# 本程序专属处理：在隔离临时 WINEPREFIX 中收集 Wine、辅助工具及音频/字体/编解码运行依赖。
mkdir -p work/wine-prefix
WINEPREFIX="$SCRIPT_DIR/work/wine-prefix" quick-sharun /usr/bin/wine* /usr/lib/wine /usr/bin/msidb /usr/bin/msiexec /usr/bin/notepad /usr/bin/regedit /usr/bin/regsvr32 /usr/bin/widl /usr/bin/wmc /usr/bin/wrc /usr/bin/function_grep.pl /usr/bin/cabextract /usr/lib/libfreetype.so* /usr/lib/libharfbuzz* /usr/lib/libgraphite* /usr/lib/libavcodec.so* /usr/lib/libavdevice.so* /usr/lib/libavfilter.so* /usr/lib/libavformat.so* /usr/lib/libavutil.so* /usr/lib/libswresample.so* /usr/lib/libswscale.so* /usr/bin/wget /usr/bin/zenity /usr/bin/unzip /usr/lib/7zip/7z /usr/lib/7zip/7z.so

# 本程序专属处理：经公共 GitHub 入口获取最新 winetricks 默认分支源码并放入 AppDir/bin。
"$SCRIPT_DIR/../Common/github/download_default_branch_source.sh" Winetricks/winetricks work/winetricks.tar.gz >/dev/null
"$SCRIPT_DIR/../Common/archive/extract_archive.sh" work/winetricks.tar.gz work/winetricks
WINETRICKS_SRC="$(find work/winetricks -maxdepth 3 -type f -path '*/src/winetricks' -print -quit)"
[[ -n "$WINETRICKS_SRC" && -s "$WINETRICKS_SRC" ]] || { echo '错误：未在 winetricks 源码归档中找到 src/winetricks。' >&2; exit 1; }
install -Dm0755 "$WINETRICKS_SRC" AppDir/bin/winetricks

# 本程序专属处理：保留 Wine 数据目录、字体以及 Arch 官方 Mono 和 Gecko 组件。
mkdir -p AppDir/share/wine
[[ -d /usr/share/wine/mono ]] || { echo '错误：未找到 /usr/share/wine/mono。' >&2; exit 1; }
[[ -d /usr/share/wine/gecko ]] || { echo '错误：未找到 /usr/share/wine/gecko。' >&2; exit 1; }
cp -a /usr/share/wine/. AppDir/share/wine/

# 复用官方代码：建立 Wine Unix 库的相对链接。
ln -sr ./AppDir/lib/wine/x86_64-unix/*.so* ./AppDir/bin

# 本程序专属处理：为包内动态链接器生成独立的临时路径。
LINKER_DIR="/tmp/.wine-appimage-$(LC_ALL=C od -An -N16 -tx1 /dev/urandom | tr -d '[:space:]')"

# 复用官方代码：恢复 Wine 的 Unix 加载器。
rm -f ./AppDir/lib/wine/x86_64-unix/wine
cp /usr/lib/wine/x86_64-unix/wine ./AppDir/lib/wine/x86_64-unix/wine

# 本程序专属处理：让 Wine 使用包内链接器，并将 anylinux.so 依赖加到包内 libc。
patchelf --set-interpreter "$LINKER_DIR/ld-linux-x86-64.so.2" ./AppDir/lib/wine/x86_64-unix/wine
patchelf --add-needed anylinux.so ./AppDir/shared/lib/libc.so.6

# 本程序专属处理：在当前用户的私有目录中原子写入包内链接器。
{
  printf '%s\n' '#!/bin/sh'
  printf "wine_linker_dir='%s'\n" "$LINKER_DIR"
  cat <<'HOOK'
if ! (umask 077; mkdir -- "$wine_linker_dir") 2>/dev/null; then
  if [ -L "$wine_linker_dir" ] || [ ! -d "$wine_linker_dir" ] ||
    [ ! -O "$wine_linker_dir" ] || [ "$(stat -c '%a' -- "$wine_linker_dir")" != 700 ]; then
    printf '%s\n' '错误：Wine 动态链接器的临时目录不可用。' >&2
    exit 1
  fi
fi

wine_linker_src="$APPDIR/shared/lib/ld-linux-x86-64.so.2"
wine_linker_dst="$wine_linker_dir/ld-linux-x86-64.so.2"
if [ -L "$wine_linker_dst" ] || [ ! -x "$wine_linker_dst" ] ||
  ! cmp -s -- "$wine_linker_src" "$wine_linker_dst"; then
  (
    wine_linker_tmp=$(mktemp -- "$wine_linker_dir/linker.XXXXXXXX") || exit 1
    trap 'rm -f -- "$wine_linker_tmp"' EXIT
    install -m0700 -- "$wine_linker_src" "$wine_linker_tmp" &&
      mv -fT -- "$wine_linker_tmp" "$wine_linker_dst"
  ) || exit 1
fi
unset wine_linker_dir wine_linker_src wine_linker_dst
HOOK
} > AppDir/bin/random-linker.src.hook
chmod +x AppDir/bin/random-linker.src.hook

# 本程序专属处理：直接打开 AppImage 且未指定命令时启动 winecfg。
cat > AppDir/bin/90-wine-default-command.hook <<'HOOK'
if [ "$#" -eq 0 ] && [ ! -f "$APPDIR/bin/${ARG0##*/}" ]; then
  set -- winecfg
fi
HOOK

# 复用官方代码：配置包内 Wine 与音频库搜索路径。
cat >> AppDir/.env <<'ENV'
LD_LIBRARY_PATH=${APPDIR}/lib:${APPDIR}/lib/sharun-preload:${APPDIR}/lib/pulseaudio:${APPDIR}/lib/alsa-lib:${APPDIR}/lib/wine/x86_64-unix
ENV

# 在包里生成中文 locale，运行时不依赖用户机器是否生成过。
mkdir -p AppDir/lib/locale
localedef --no-archive -i zh_CN -f UTF-8 AppDir/lib/locale/zh_CN.utf8
cat >> AppDir/.env <<'ENV'
LANG=zh_CN.UTF-8
LANGUAGE=zh_CN:zh
LC_ALL=zh_CN.UTF-8
LC_MESSAGES=zh_CN.UTF-8
LOCPATH=${SHARUN_DIR}/lib/locale
ENV

# 本程序专属处理：隔离 fontconfig 配置与缓存，避免与宿主机缓存版本冲突导致每次启动重扫字体。
mkdir -p AppDir/etc/fonts
cat > AppDir/etc/fonts/wine-fonts.conf <<'EOF_FONTCONFIG'
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
<fontconfig>
  <dir>/usr/share/fonts</dir>
  <cachedir prefix="xdg">wine-appimage-fontconfig</cachedir>
</fontconfig>
EOF_FONTCONFIG
cat >> AppDir/.env <<'ENV'
FONTCONFIG_FILE=${SHARUN_DIR}/etc/fonts/wine-fonts.conf
FONTCONFIG_PATH=${SHARUN_DIR}/etc/fonts
ENV

# 复用官方代码：剥离 Windows DLL 的调试符号。
if [ "$ARCH" = 'x86_64' ]; then
  x86_64-w64-mingw32-strip -R .comment --strip-unneeded ./AppDir/lib/wine/x86_64-windows/*.dll
  i686-w64-mingw32-strip -R .comment --strip-unneeded ./AppDir/lib/wine/i386-windows/*.dll
fi

# 把 AppDir 打成 AppImage。
quick-sharun --make-appimage

# 打包成功后用公共脚本记下版本。
"$SCRIPT_DIR/../Common/build/save_appimage_version.sh" "dist/wine.AppImage" "$VERSION" dist/version.txt
