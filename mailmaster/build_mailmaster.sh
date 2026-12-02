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
"$SCRIPT_DIR/../Common/apt/install_packages.sh" adwaita-icon-theme dpkg-dev fcitx5-frontend-qt5 gnome-themes-extra-data imagemagick libasound2t64 libcups2t64 libegl1 libgbm1 libgdk-pixbuf2.0-bin libgl1 libglib2.0-bin libgtk-3-bin libgtk-3-dev libnspr4 libnss-wrapper libnss3 libpulse0 librsvg2-bin libsasl2-2 libxcb-icccm4 libxcb-image0 libxcb-keysyms1 libxcb-render-util0 libxcb-util1 libxcb-xinerama0 libxcb-xkb1 libxkbcommon-x11-0 locales qtbase5-dev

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

# 本程序专属处理：修正附件选择器的起始目录，避免默认落在包内运行目录。
bash "$SCRIPT_DIR/patches/prepare_attachment_dialog.sh" "$APP_ROOT" "$SOURCE_DIR"

# 复制构建环境中的 NSS 核心库及其配套动态加载模块。
"$SCRIPT_DIR/../Common/linuxdeploy/copy_nss_runtime.sh" "$APPDIR/usr/lib" --with-nspr

# 下载并解包应用所需的图标与主题资源。
"$SCRIPT_DIR/../Common/apt/download_and_extract_packages.sh" "$APPDIR" adwaita-icon-theme gnome-themes-extra-data

# 本程序专属处理：复用官方 desktop 并修正 AppImage 所需字段，将 logo.ico 转为 256×256 PNG 图标供 linuxdeploy 部署。
DESKTOP_FILE="$APPDIR/usr/share/applications/mailmaster.desktop"
ICON_FILE="$APPDIR/usr/share/icons/hicolor/256x256/apps/mailmaster.png"
sed -i -e 's|^Exec=.*$|Exec=mailmaster %U|' -e 's|^Icon=.*$|Icon=mailmaster|' -e 's|^Keywords=\(.*[^;]\)$|Keywords=\1;|' "$DESKTOP_FILE"
grep -q '^Categories=' "$DESKTOP_FILE" || printf 'Categories=Network;Email;\n' >> "$DESKTOP_FILE"
grep -q '^StartupWMClass=' "$DESKTOP_FILE" || printf 'StartupWMClass=mailmaster\n' >> "$DESKTOP_FILE"
mkdir -p "$(dirname "$ICON_FILE")" "$SOURCE_DIR/ico-frames"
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

# 设置程序、运行库和共享数据的搜索路径。
export PATH="$HERE/opt/mailmaster:$HERE/usr/bin${PATH:+:$PATH}"
export LD_LIBRARY_PATH="$HERE/opt/mailmaster:$HERE/opt/mailmaster/lib:$HERE/usr/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export XDG_DATA_DIRS="$HERE/usr/share${XDG_DATA_DIRS:+:$XDG_DATA_DIRS}"

# GTK 运行环境：指定 GSettings schema 和 GIO 动态模块的目录。
export GSETTINGS_SCHEMA_DIR="$HERE/usr/share/glib-2.0/schemas${GSETTINGS_SCHEMA_DIR:+:$GSETTINGS_SCHEMA_DIR}"
export GIO_MODULE_DIR="$HERE/usr/lib/x86_64-linux-gnu/gio/modules"

# 本程序专属处理：保持包根目录变量、包内简体中文 locale、私有 Qt 5 插件路径、主题隔离与 XCB 后端。
export APPDIR="${APPDIR:-$HERE}"
export LOCPATH="$HERE/usr/lib/locale${LOCPATH:+:$LOCPATH}"
unset QT_QPA_PLATFORMTHEME QT_STYLE_OVERRIDE QT_QUICK_CONTROLS_STYLE
export QT_QPA_PLATFORM=xcb
export QT_XCB_GL_INTEGRATION=none
export QT_PLUGIN_PATH="$HERE/opt/mailmaster/plugins"

# 本程序专属处理：在官方运行目录中启动程序，保持 CEF 与相邻资源的相对路径。
cd "$HERE/opt/mailmaster"

# 启动包内程序，并保留传入的命令行参数。
exec env LC_ALL=zh_CN.UTF-8 LANG=zh_CN.UTF-8 LANGUAGE=zh_CN:zh "$HERE/opt/mailmaster/mailmaster" --no-sandbox "$@"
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

# 本程序专属处理：GTK 部署完成后，以包内私有库优先收集主程序、CEF、Qt 5 XCB 平台插件、Fcitx5 输入法模块与音频库依赖。
MULTIARCH="$(dpkg-architecture -qDEB_HOST_MULTIARCH)"
LD_LIBRARY_PATH="$APP_ROOT:$APP_ROOT/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" linuxdeploy --appdir "$APPDIR" --desktop-file "$DESKTOP_FILE" --deploy-deps-only "$APP_ROOT/mailmaster" --deploy-deps-only "$APP_ROOT/libmastercore.so" --deploy-deps-only "$APP_ROOT/libcef.so" --deploy-deps-only "$APP_ROOT/plugins/platforms/libqxcb.so" --deploy-deps-only "$APP_ROOT/plugins/platforminputcontexts/libfcitx5platforminputcontextplugin.so" --library "/usr/lib/$MULTIARCH/libpulse.so.0" --library "/usr/lib/$MULTIARCH/libpulse-simple.so.0"

# 本程序专属处理：清理 linuxdeploy 重复复制到 usr/lib 的包内私有库，避免与 opt/mailmaster 重复占用体积。
shopt -s nullglob
for lib in "$APP_ROOT"/*.so* "$APP_ROOT"/lib/*.so*; do
  rm -f "$APPDIR/usr/lib/$(basename "$lib")"
done
shopt -u nullglob

# 封装最终 AppImage，成功后输出 SHA-256 校验值并保存版本号。
"$SCRIPT_DIR/../Common/linuxdeploy/package_appimage.sh" "$APPIMAGETOOL" "$APPDIR" "$OUTFILE" "$RUNTIME_FILE" "$VERSION"
