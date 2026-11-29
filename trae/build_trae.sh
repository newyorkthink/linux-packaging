#!/usr/bin/env bash

# 命令失败、用了没定义的变量，或管道里任一命令失败，就退出。
set -Eeuo pipefail

# 切到脚本所在目录，后面的 AppDir 和 dist 都写在这里。
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# 打包工具。GTK、输入法不要塞进这一行。
"$SCRIPT_DIR/../Common/arch/install_packages.sh" --base
# 安装 AUR 软件包及运行依赖。
"$SCRIPT_DIR/../Common/arch/install_packages.sh" "trae" gtk3 fcitx5-gtk zeromq libappindicator-gtk3 libnotify libxss libxtst lsof libx11 libxext libxi libxrandr libxcomposite libxdamage libxfixes mesa libglvnd libva libvdpau pulseaudio pulseaudio-alsa pipewire-audio

# 清掉上次的打包目录。
"$SCRIPT_DIR/../Common/build/prepare_x86_64_workspace.sh" "$SCRIPT_DIR" --skip-create AppDir dist work
mkdir -p AppDir/bin


# 本程序专属处理：经公共 AUR tar 入口独立下载官方 x64 归档并校验 BLAKE2b 摘要，同次写入来源元数据。
"$SCRIPT_DIR/../Common/aur/download_tar_source.sh" "trae" "x86_64" work/app.tar.gz work/source.env

# 解包官方 tar 包。
"$SCRIPT_DIR/../Common/archive/extract_archive.sh" work/app.tar.gz work/unpacked

# 本程序专属处理：兼容官方 tar 顶层直出或单层子目录布局，定位主程序目录后原样放进 AppDir/bin。
TRAE_ROOT="work/unpacked"
if [[ ! -f "$TRAE_ROOT/trae" ]]; then
  TRAE_BINARY="$(find "$TRAE_ROOT" -maxdepth 2 -type f -name trae -print -quit)"
  [[ -n "$TRAE_BINARY" ]] || { echo "错误：未在解包目录中找到 trae 主程序。" >&2; exit 1; }
  TRAE_ROOT="$(dirname "$TRAE_BINARY")"
fi
cp -a "$TRAE_ROOT/." AppDir/bin/
chmod +x AppDir/bin/trae

# 本程序专属处理：若官方包包含 chrome-sandbox 则清除 setuid 位，适配 AppImage 无特权挂载环境。
if [[ -e AppDir/bin/chrome-sandbox ]]; then
  chmod 0755 AppDir/bin/chrome-sandbox
fi

# 本程序专属处理：移除会与系统 gcc-libs 冲突的 ckg 自带运行库，与 AUR trae 保持一致。
rm -f AppDir/bin/resources/app/modules/ckg/binary/libstdc++.so.6 AppDir/bin/resources/app/modules/ckg/binary/libgcc_s.so.1

# 本程序专属处理：复制 AUR 桌面文件，沿用 AppImage 的启动命令和图标名。
cp /usr/share/applications/trae.desktop work/trae.desktop
sed -i -e 's#^Exec=.*#Exec=trae %U#' -e 's#^Icon=.*#Icon=trae#' work/trae.desktop

# 把当前机器架构传给 quick-sharun。
export ARCH="$(uname -m)"
# 成品里的应用名。
export APPNAME="Trae"
# 包里的真实程序名。
export MAIN_BIN="trae"
# 让窗口对上 desktop 里的 StartupWMClass。
export STARTUPWMCLASS="Trae"
# 使用系统里装好的图标。
export ICON="/usr/share/icons/hicolor/512x512/apps/trae.png"
# 本程序专属处理：使用已适配 AppImage 启动命令的桌面入口文件。
export DESKTOP="$SCRIPT_DIR/work/trae.desktop"
# 把 AppImage 写到脚本目录下的 dist。
export OUTPATH="$SCRIPT_DIR/dist"
# 固定最终 AppImage 的文件名。
export OUTNAME="trae.AppImage"
# 这是 GTK 3 程序。输入模块由 quick-sharun 自己收集。
export DEPLOY_GTK=1
# 本程序专属处理：保留图形与音频运行依赖部署设置。
export DEPLOY_OPENGL=1 DEPLOY_VULKAN=1 DEPLOY_PIPEWIRE=1

# 本程序专属处理：从同次 AUR 下载元数据写出上游版本号，再由公共版本入口读取。
source work/source.env
printf '%s\n' "$PACKAGE_VERSION" > work/source-version.txt

# 读取本次打包使用的版本。
VERSION="$("$SCRIPT_DIR/../Common/build/read_app_version.sh" text work/source-version.txt --desktop "$DESKTOP")"

# 本程序专属处理：确认已安装的桌面资源和本次解包的 tar 包属于同一版本。
TRAE_INSTALLED_VERSION="$("$SCRIPT_DIR/../Common/build/read_app_version.sh" pacman "trae")"
[[ "$TRAE_INSTALLED_VERSION" == "$VERSION" ]] || {
  printf '错误：已安装的 Trae 版本 %s 与下载的 tar 包版本 %s 不一致。\n' "$TRAE_INSTALLED_VERSION" "$VERSION" >&2
  exit 1
}

# 本程序专属处理：顶层 libaha_net.so 依赖包内私有 libsscronet.so，仅在构建阶段补充其目录供 quick-sharun 解析依赖。
mapfile -t SSCRONET_LIBS < <(find -L "$SCRIPT_DIR/AppDir/bin" -type f -name 'libsscronet.so' -print)
(( ${#SSCRONET_LIBS[@]} > 0 )) || { echo "错误：未在 Trae 包内找到 libsscronet.so。" >&2; exit 1; }
SSCRONET_DIRS=""
for sscronet_lib in "${SSCRONET_LIBS[@]}"; do
  sscronet_dir="$(dirname "$sscronet_lib")"
  case ":$SSCRONET_DIRS:" in
    *":$sscronet_dir:"*) ;;
    *) SSCRONET_DIRS="${SSCRONET_DIRS:+$SSCRONET_DIRS:}$sscronet_dir" ;;
  esac
done
BUILD_LD_LIBRARY_PATH="${SSCRONET_DIRS}${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"

# 本程序专属处理：忽略未匹配到文件的运行库通配符。
shopt -s nullglob

# 收集程序及其运行依赖。
LD_LIBRARY_PATH="$BUILD_LD_LIBRARY_PATH" quick-sharun AppDir/bin/* /usr/bin/hostname /usr/lib/libnss* /usr/lib/libsoftokn3.so /usr/lib/libfreeblpriv3.so /usr/lib/pkcs11/* /usr/lib/libzmq.so* /usr/lib/gtk-3.0/3.0.0/immodules/im-ibus.so /usr/lib/gtk-3.0/3.0.0/immodules/im-fcitx5.so
shopt -u nullglob

# 在包里生成中文 locale，运行时不依赖用户机器是否生成过。
mkdir -p AppDir/lib/locale
localedef --no-archive -i zh_CN -f UTF-8 AppDir/lib/locale/zh_CN.utf8
cat >> AppDir/.env <<'ENV'
LANG=zh_CN.UTF-8
LANGUAGE=zh_CN:zh
LC_MESSAGES=zh_CN.UTF-8
LOCPATH=${SHARUN_DIR}/lib/locale
ENV

# 把 AppDir 打成 AppImage。
quick-sharun --make-appimage

# 打包成功后用公共脚本记下版本。
"$SCRIPT_DIR/../Common/build/save_appimage_version.sh" "dist/trae.AppImage" "$VERSION" dist/version.txt
