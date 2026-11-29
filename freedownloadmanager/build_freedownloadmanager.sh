#!/usr/bin/env bash

# 命令失败、用了没定义的变量，或管道里任一命令失败，就退出。
set -Eeuo pipefail

# 切到脚本所在目录，后面的 AppDir 和 dist 都写在这里。
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# 打包工具。GTK、输入法不要塞进这一行。
"$SCRIPT_DIR/../Common/arch/install_packages.sh" --base
# 安装 AUR 软件包、运行依赖及 DEB 解包工具。
"$SCRIPT_DIR/../Common/arch/install_packages.sh" --aur-deb "freedownloadmanager" "$(uname -m)" --wayback --source-filename 'freedownloadmanager-{version}-amd64.deb' -- dpkg ffmpeg gst-plugins-base libtorrent qt6-wayland glibc gcc-libs zlib libx11 libxext libxi libxtst libxss libxrandr libxinerama libxcomposite libxdamage libxfixes libxcb libxkbcommon-x11 mesa libglvnd libva libvdpau vulkan-icd-loader alsa-lib pulseaudio pulseaudio-alsa pipewire-audio gtk3 fcitx5-qt adwaita-icon-theme freetype2 harfbuzz cairo librsvg qt6-base qt6-declarative qt6-svg qt6-multimedia qt6ct kvantum lxqt-qtplugin

# 清掉上次的打包目录。
"$SCRIPT_DIR/../Common/build/prepare_x86_64_workspace.sh" "$SCRIPT_DIR" --skip-create AppDir dist work
mkdir -p AppDir/bin


# 下载官方当前 DEB。
"$SCRIPT_DIR/../Common/aur/download_deb_source.sh" "freedownloadmanager" "$(uname -m)" work/app.deb --wayback --source-filename 'freedownloadmanager-{version}-amd64.deb' --version-file work/source-version.txt

# 解包官方 DEB。
"$SCRIPT_DIR/../Common/archive/extract_archive.sh" work/app.deb work/unpacked

# 本程序专属处理：只把主程序放入 AppDir/bin，避免提前混入 DEB 自带的私有 Qt6 与 ICU 运行库目录。
cp -a work/unpacked/opt/freedownloadmanager/fdm AppDir/bin/
compgen -G "work/unpacked/opt/freedownloadmanager/lib/libdownloads*.so*" >/dev/null || {
  echo '错误：官方 DEB 中未找到 FDM 下载模块。' >&2
  exit 1
}

# 把当前机器架构传给 quick-sharun。
export ARCH="$(uname -m)"
# 成品里的应用名。
export APPNAME="Free Download Manager"
# 包里的真实程序名。
export MAIN_BIN="fdm"
# 让窗口对上 desktop 里的 StartupWMClass。
export STARTUPWMCLASS="Free Download Manager"
# 使用系统里装好的图标。
export ICON="/opt/freedownloadmanager/icon.png"
# 使用系统里装好的桌面入口文件。
export DESKTOP="/usr/share/applications/freedownloadmanager.desktop"
# 把 AppImage 写到脚本目录下的 dist。
export OUTPATH="$SCRIPT_DIR/dist"
# 固定最终 AppImage 的文件名。
export OUTNAME="freedownloadmanager.AppImage"
# 官方包依赖 qt6-base，打包时打入 Qt。
export DEPLOY_QT=1
# 本程序专属处理：保留 GTK 3 对话框、图形、音频和 locale 部署配置。
export DEPLOY_GTK=1 DEPLOY_OPENGL=1 DEPLOY_VULKAN=1 DEPLOY_PIPEWIRE=1 DEPLOY_LOCALE=1

# 读取本次打包使用的版本。
VERSION="$("$SCRIPT_DIR/../Common/build/read_app_version.sh" text work/source-version.txt)"

# 本程序专属处理：确认已安装的桌面资源与本次解包的 DEB 属于同一版本。
FDM_INSTALLED_VERSION="$("$SCRIPT_DIR/../Common/build/read_app_version.sh" pacman "freedownloadmanager")"
[[ "$FDM_INSTALLED_VERSION" == "$VERSION" ]] || {
  printf '错误：已安装的 FDM 版本 %s 与下载的 DEB 版本 %s 不一致。\n' "$FDM_INSTALLED_VERSION" "$VERSION" >&2
  exit 1
}

# 本程序专属处理：忽略未匹配到文件的运行库通配符。
shopt -s nullglob

# 收集程序及其运行依赖。
LD_LIBRARY_PATH="/usr/lib:$SCRIPT_DIR/work/unpacked/opt/freedownloadmanager/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" quick-sharun AppDir/bin/fdm work/unpacked/opt/freedownloadmanager/lib/libdownloads*.so* work/unpacked/opt/freedownloadmanager/lib/liblogger.so* work/unpacked/opt/freedownloadmanager/lib/libvmsclshared.so* work/unpacked/opt/freedownloadmanager/lib/libquazip.so* /usr/bin/xdg-open /usr/lib/qt6/plugins/platforminputcontexts/libibusplatforminputcontextplugin.so /usr/lib/qt6/plugins/platforminputcontexts/libfcitx5platforminputcontextplugin.so /usr/lib/qt6/plugins/networkinformation/libqnetworkmanager.so /usr/lib/qt6/plugins/networkinformation/libqglib.so /usr/lib/libnss* /usr/lib/libsoftokn3.so /usr/lib/libfreeblpriv3.so /usr/lib/pkcs11/*
shopt -u nullglob

# 本程序专属处理：恢复 FDM 在 bin/lib 搜索按需下载模块的相对目录，并保留官方翻译资源。
FDM_DEPLOYED_LIB_FILE="$(find AppDir/lib AppDir/shared -type f -name 'libdownloads*.so*' -print -quit 2>/dev/null || true)"
[[ -n "$FDM_DEPLOYED_LIB_FILE" ]] || {
  echo '错误：部署目录中未找到 FDM 下载模块。' >&2
  exit 1
}
FDM_DEPLOYED_LIB_DIR="${FDM_DEPLOYED_LIB_FILE%/*}"
if [[ "$FDM_DEPLOYED_LIB_DIR" != AppDir/lib && "$FDM_DEPLOYED_LIB_DIR" != AppDir/shared/lib ]]; then
  ln -s "../${FDM_DEPLOYED_LIB_DIR#AppDir/}" AppDir/bin/lib
else
  mkdir -p AppDir/bin/lib
  while IFS= read -r -d '' lib_entry; do
    ln -s "../../${FDM_DEPLOYED_LIB_DIR#AppDir/}/${lib_entry##*/}" "AppDir/bin/lib/${lib_entry##*/}"
  done < <(
    find "$FDM_DEPLOYED_LIB_DIR" -maxdepth 1 \( -type f -o -type l \) \
      \( -name 'libdownloads*.so*' -o -name 'liblogger.so*' -o -name 'libvmsclshared.so*' -o -name 'libquazip.so*' \) \
      -print0
  )
fi
mkdir -p AppDir/shared/bin
cp -a work/unpacked/opt/freedownloadmanager/translations AppDir/shared/bin/
ln -s ../shared/bin/translations AppDir/bin/translations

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
"$SCRIPT_DIR/../Common/build/save_appimage_version.sh" "dist/freedownloadmanager.AppImage" "$VERSION" dist/version.txt
