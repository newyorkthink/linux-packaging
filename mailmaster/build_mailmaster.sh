#!/usr/bin/env bash

############# 初始化脚本 #############

# 启用严格模式，在命令执行失败、引用未定义变量或管道执行失败时退出。
set -Eeuo pipefail

# 获取脚本所在目录的绝对路径。
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

############# 准备构建目录 #############

# 设置构建路径，并清理、重建当前应用的 source、AppDir 和 dist 目录。
source "$SCRIPT_DIR/../Common/linuxdeploy/prepare_build_workspace.sh" "$SCRIPT_DIR" "mailmaster"

############# 准备构建环境 #############

# 安装构建工具和应用所需的依赖包。
"$SCRIPT_DIR/../Common/apt/install_packages.sh" adwaita-icon-theme dpkg-dev fcitx5-frontend-qt5 gnome-themes-extra-data imagemagick libasound2t64 libcups2t64 libegl1 libfcitx5-qt1 libgbm1 libgdk-pixbuf2.0-bin libgl1 libglib2.0-bin libgtk-3-bin libgtk-3-dev libnotify4 libnspr4 libnss-wrapper libnss3 libpulse0 librsvg2-bin libsasl2-2 libsecret-1-0 libva2 libvdpau1 libvulkan1 libxcb-cursor0 libxcb-icccm4 libxcb-image0 libxcb-keysyms1 libxcb-render-util0 libxcb-xinerama0 libxcb-xkb1 libxkbcommon-x11-0 libxss1 libxtst6 locales qtbase5-dev

############# 下载打包工具 #############

# 下载并校验打包工具及所需插件，随后加载构建环境配置。
source "$SCRIPT_DIR/../Common/linuxdeploy/prepare_linuxdeploy_tools.sh" "$TOOLS_DIR" gtk "$INTERMEDIATE_APPIMAGE" "$RUNTIME_FILE"

############ 初始化 AppDir #############

# 首次运行 linuxdeploy，创建 AppDir 的基础目录。
"$SCRIPT_DIR/../Common/linuxdeploy/initialize_appdir.sh" "$APPDIR" "$TOOLS_DIR/linuxdeploy"

############ 下载并准备应用 #############

# 本程序专属处理：通过公共 AUR 下载入口独立获取并校验官方 MailMaster DEB 及版本。
"$SCRIPT_DIR/../Common/aur/download_deb_source.sh" mailmaster x86_64 "$SOURCE_DIR/mailmaster.deb" --source-filename 'mailmaster-{version}.deb' --version-file "$SOURCE_DIR/source-version.txt"

# 读取本次打包使用的版本。
VERSION="$("$SCRIPT_DIR/../Common/build/read_app_version.sh" text "$SOURCE_DIR/source-version.txt")"

# 解包已校验的官方预编译归档。
"$SCRIPT_DIR/../Common/archive/extract_archive.sh" "$SOURCE_DIR/mailmaster.deb" "$APPDIR"

########## 准备桌面资源和运行库 #########

# 本程序专属处理：定位官方应用目录，补齐 NSS Wrapper、SASL2 与 GConf 兼容库。
APP_ROOT="$APPDIR/opt/mailmaster"
NSS_WRAPPER_LIB="$(dpkg -L libnss-wrapper | awk '/libnss_wrapper\.so$/ { print; exit }')"
SASL2_LIB="$(dpkg -L libsasl2-2 | awk '/\/libsasl2\.so\.2$/ { print; exit }')"
FCITX5_QT5_PLUGIN="$(dpkg -L fcitx5-frontend-qt5 | awk '/libfcitx5platforminputcontextplugin\.so$/ { print; exit }')"
cp -aL "$NSS_WRAPPER_LIB" "$APP_ROOT/lib/libnss_wrapper.so"
cp -aL "$SASL2_LIB" "$APP_ROOT/lib/libsasl2.so.2"
gcc -shared -fPIC -Wl,-soname,libgconf-2.so.4 -o "$APP_ROOT/lib/libgconf-2.so.4" "$SCRIPT_DIR/patches/gconf-stub.c"

# 本程序专属处理：停用不兼容的 XCB GL 集成与旧版 Fcitx 插件，放入 Ubuntu Qt 5 Fcitx5 模块。
shopt -s nullglob
for plugin in "$APP_ROOT"/plugins/xcbglintegrations/*.so; do
  mv -- "$plugin" "$plugin.disabled"
done
shopt -u nullglob
if [[ -f "$APP_ROOT/plugins/platforminputcontexts/libfcitxplatforminputcontextplugin.so" ]]; then
  mv -- "$APP_ROOT/plugins/platforminputcontexts/libfcitxplatforminputcontextplugin.so"{,.disabled}
fi
install -m 0644 "$FCITX5_QT5_PLUGIN" "$APP_ROOT/plugins/platforminputcontexts/"

# 本程序专属处理：配合 CEF 的 --no-sandbox 启动参数，清除 chrome-sandbox 的 setuid 位。
if [[ -f "$APP_ROOT/chrome-sandbox" ]]; then
  chmod 0755 "$APP_ROOT/chrome-sandbox"
fi

# 本程序专属处理：修正附件选择器的起始目录，避免默认落在包内运行目录。
bash "$SCRIPT_DIR/patches/prepare_attachment_dialog.sh" "$APP_ROOT" "$SOURCE_DIR"

# 复制构建环境中的 NSS 核心库及其配套动态加载模块。
"$SCRIPT_DIR/../Common/linuxdeploy/copy_nss_runtime.sh" "$APPDIR/usr/lib" --with-nspr

# 下载并解包应用所需的图标与主题资源。
"$SCRIPT_DIR/../Common/apt/download_and_extract_packages.sh" "$APPDIR" adwaita-icon-theme gnome-themes-extra-data

# 本程序专属处理：准备标准桌面入口及 256×256 PNG 图标供 linuxdeploy 部署。
DESKTOP_FILE="$APPDIR/usr/share/applications/mailmaster.desktop"
ICON_FILE="$APPDIR/usr/share/icons/hicolor/256x256/apps/mailmaster.png"
mkdir -p "$(dirname "$DESKTOP_FILE")" "$(dirname "$ICON_FILE")" "$SOURCE_DIR/ico-frames"
cat > "$DESKTOP_FILE" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=网易邮箱大师
GenericName=邮箱
Comment=高效强大的全平台邮箱客户端
Exec=mailmaster %U
Icon=mailmaster
Terminal=false
StartupNotify=true
StartupWMClass=mailmaster
Categories=Network;Email;
MimeType=message/rfc822;x-scheme-handler/mailto;text/calendar;text/vcard;text/x-vcard;x-scheme-handler/webcal;x-scheme-handler/webcals;x-scheme-handler/mid;
DESKTOP
convert "$APP_ROOT/logo.ico" "$SOURCE_DIR/ico-frames/frame-%02d.png"
BEST_ICON_FRAME="$(identify -format '%[fx:w*h] %i\n' "$SOURCE_DIR/ico-frames"/frame-*.png | sort -rn | awk 'NR==1 { print $2 }')"
convert "$BEST_ICON_FRAME" -resize 256x256 "$ICON_FILE"

# 在包里生成中文 locale，运行时不依赖用户机器是否生成过。
"$SCRIPT_DIR/../Common/linuxdeploy/prepare_locale.sh" zh_CN UTF-8 "$APPDIR/usr/lib/locale/zh_CN.utf8"

# 本程序专属处理：同时保留 zh_CN.UTF-8 名称，兼容不同查询方式下的包内中文 locale。
ln -sfn zh_CN.utf8 "$APPDIR/usr/lib/locale/zh_CN.UTF-8"

############# 准备 AppRun ##############

# 在 AppDir 根目录创建完整的 AppRun 启动脚本。
cat > "$APPDIR/AppRun" <<'APPRUN'
#!/usr/bin/env bash

# 启用严格模式，在命令执行失败、引用未定义变量或管道执行失败时退出。
set -Eeuo pipefail

# 获取脚本所在目录的绝对路径。
HERE="$(dirname "$(readlink -f "${0}")")"

# 本程序专属处理：向附件选择器兼容层传递包根目录。
export APPDIR="$HERE"

# 设置简体中文界面环境。
export LOCPATH="$HERE/usr/lib/locale${LOCPATH:+:$LOCPATH}"
export LANG=zh_CN.UTF-8
export LANGUAGE=zh_CN:zh

# 设置程序、运行库和共享数据的搜索路径。
export PATH="$HERE/opt/mailmaster:$HERE/usr/bin${PATH:+:$PATH}"
export LD_LIBRARY_PATH="$HERE/opt/mailmaster:$HERE/opt/mailmaster/lib:$HERE/usr/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export XDG_DATA_DIRS="$HERE/usr/share${XDG_DATA_DIRS:+:$XDG_DATA_DIRS}"

# GTK 运行环境：指定 GSettings schema 和 GIO 动态模块的目录。
export GSETTINGS_SCHEMA_DIR="$HERE/usr/share/glib-2.0/schemas${GSETTINGS_SCHEMA_DIR:+:$GSETTINGS_SCHEMA_DIR}"
export GIO_MODULE_DIR="$HERE/usr/lib/x86_64-linux-gnu/gio/modules"

# 本程序专属处理：保持私有 Qt 5 插件路径、主题隔离、XCB 后端与输入法默认值。
unset QT_QPA_PLATFORMTHEME QT_STYLE_OVERRIDE QT_QUICK_CONTROLS_STYLE
export QT_QPA_PLATFORM=xcb
export QT_XCB_GL_INTEGRATION=none
export QT_PLUGIN_PATH="$HERE/opt/mailmaster/plugins"
export QT_QPA_PLATFORM_PLUGIN_PATH="$HERE/opt/mailmaster/plugins/platforms"
export QT_IM_MODULE="${QT_IM_MODULE:-ibus}"

# 本程序专属处理：在官方运行目录中启动程序，保持 CEF 与相邻资源的相对路径。
cd "$HERE/opt/mailmaster"

# 启动包内程序，并保留传入的命令行参数。
exec "$HERE/opt/mailmaster/mailmaster" --no-sandbox "$@"
APPRUN

# 为启动脚本添加执行权限。
chmod +x "$APPDIR/AppRun"

############### 核心打包 ###############

# 指定 GTK 主版本。
export DEPLOY_GTK_VERSION=3

# 本程序专属处理：部署时保留私有运行库原始符号。
export NO_STRIP=1

# 再次运行 linuxdeploy，部署运行资源并生成中间 AppImage。
export ARCH=x86_64; linuxdeploy --appdir AppDir --desktop-file "$DESKTOP_FILE" --icon-file "$ICON_FILE" --plugin gtk --output appimage

############### 整理产物 ###############

# 本程序专属处理：GTK 部署完成后，以包内私有库优先收集主程序、CEF、Qt 5 输入法模块与音频库依赖。
MULTIARCH="$(dpkg-architecture -qDEB_HOST_MULTIARCH)"
DEPLOY_DEPS=(
  --deploy-deps-only "$APP_ROOT/mailmaster"
  --deploy-deps-only "$APP_ROOT/plugins/platforminputcontexts/libfcitx5platforminputcontextplugin.so"
)
if [[ -f "$APP_ROOT/libmastercore.so" ]]; then
  DEPLOY_DEPS+=(--deploy-deps-only "$APP_ROOT/libmastercore.so")
fi
if [[ -f "$APP_ROOT/plugins/platforminputcontexts/libibusplatforminputcontextplugin.so" ]]; then
  DEPLOY_DEPS+=(--deploy-deps-only "$APP_ROOT/plugins/platforminputcontexts/libibusplatforminputcontextplugin.so")
fi
CEF_LIB="$(find "$APP_ROOT" -maxdepth 2 -name 'libcef.so' -print -quit)"
if [[ -n "$CEF_LIB" ]]; then
  DEPLOY_DEPS+=(--deploy-deps-only "$CEF_LIB")
fi
LD_LIBRARY_PATH="$APP_ROOT:$APP_ROOT/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" linuxdeploy --appdir "$APPDIR" --desktop-file "$DESKTOP_FILE" "${DEPLOY_DEPS[@]}" --library "/usr/lib/$MULTIARCH/libpulse.so.0" --library "/usr/lib/$MULTIARCH/libpulse-simple.so.0"

# 封装最终 AppImage，成功后输出 SHA-256 校验值并保存版本号。
"$SCRIPT_DIR/../Common/linuxdeploy/package_appimage.sh" "$APPIMAGETOOL" "$APPDIR" "$OUTFILE" "$RUNTIME_FILE" "$VERSION"
