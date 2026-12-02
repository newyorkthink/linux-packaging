#!/usr/bin/env bash

############# 初始化脚本 #############

# 启用严格模式，在命令执行失败、引用未定义变量或管道执行失败时退出。
set -Eeuo pipefail

# 获取脚本所在目录的绝对路径。
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

############# 准备构建目录 #############

# 设置构建路径，并清理、重建当前应用的 source、AppDir 和 dist 目录。
source "$SCRIPT_DIR/../Common/linuxdeploy/prepare_build_workspace.sh" "$SCRIPT_DIR" mediacenter

############# 准备构建环境 #############

# 安装构建工具和应用所需的依赖包。
"$SCRIPT_DIR/../Common/apt/install_packages.sh" adwaita-icon-theme dpkg-dev fcitx5-frontend-gtk3 gnome-themes-extra ibus-gtk3 imagemagick libasound2-plugins libasound2t64 libatk-bridge2.0-0t64 libatk1.0-0t64 libatspi2.0-0t64 libcairo2 libcups2t64 libdbus-1-3 libdrm2 libegl1 libfribidi0 libgbm1 libgdk-pixbuf-2.0-dev libgdk-pixbuf2.0-bin libgirepository1.0-dev libgl1 libglib2.0-bin libglib2.0-dev libgomp1 libgtk-3-bin libgtk-3-dev libharfbuzz0b liblcms2-2 libnspr4 libnss3 libpango-1.0-0 libpango1.0-dev libpangocairo-1.0-0 libpangoft2-1.0-0 libpulse0 librsvg2-bin librsvg2-common librsvg2-dev libva-drm2 libva2 libvulkan1 libwebkit2gtk-4.1-dev libx11-6 libx11-xcb1 libxcb1 libxcomposite1 libxcursor1 libxdamage1 libxext6 libxfixes3 libxi6 libxinerama1 libxkbcommon0 libxrandr2 libxrender1 libxshmfence1 libxss1 libxtst6 locales pkgconf

############# 下载打包工具 #############

# 下载并校验打包工具及所需插件，随后加载构建环境配置。
source "$SCRIPT_DIR/../Common/linuxdeploy/prepare_linuxdeploy_tools.sh" "$TOOLS_DIR" gtk "$INTERMEDIATE_APPIMAGE" "$RUNTIME_FILE"

############ 初始化 AppDir #############

# 首次运行 linuxdeploy，创建 AppDir 的基础目录。
"$SCRIPT_DIR/../Common/linuxdeploy/initialize_appdir.sh" "$APPDIR" "$TOOLS_DIR/linuxdeploy"

############ 下载并准备应用 #############

# 本程序专属处理：通过公共 AUR 下载入口独立获取并校验官方 JRiver Media Center DEB 及版本。
"$SCRIPT_DIR/../Common/aur/download_deb_source.sh" jriver-media-center x86_64 "$SOURCE_DIR/mediacenter.deb" --source-filename 'MediaCenter-{version}-amd64.deb' --version-file "$SOURCE_DIR/source-version.txt"

# 读取本次打包使用的版本。
VERSION="$("$SCRIPT_DIR/../Common/build/read_app_version.sh" text "$SOURCE_DIR/source-version.txt")"

# 解包已校验的官方预编译归档。
"$SCRIPT_DIR/../Common/archive/extract_archive.sh" "$SOURCE_DIR/mediacenter.deb" "$APPDIR"

########## 准备桌面资源和运行库 #########

# 在包里生成中文 locale，运行时不依赖用户机器是否生成过。
"$SCRIPT_DIR/../Common/linuxdeploy/prepare_locale.sh" zh_CN UTF-8 "$APPDIR/usr/lib/locale/zh_CN.UTF-8"

# 本程序专属处理：同时保留 zh_CN.utf8 名称，兼容不同查询方式下的包内中文 locale。
ln -sfn zh_CN.UTF-8 "$APPDIR/usr/lib/locale/zh_CN.utf8"

# 下载并解包应用所需的图标与主题资源。
"$SCRIPT_DIR/../Common/apt/download_and_extract_packages.sh" "$APPDIR" adwaita-icon-theme gnome-themes-extra-data

# 复制构建环境中的 NSS 核心库及其配套动态加载模块。
"$SCRIPT_DIR/../Common/linuxdeploy/copy_nss_runtime.sh" "$APPDIR/usr/lib" --with-nspr

# 本程序专属处理：编译启动期预解析 dlsym 的 path-mapping.so、按二进制匹配自动准备私有 CEF 与 JRWeb 包装、补齐 ALSA Pulse 音频插件及桌面图标。
"$SCRIPT_DIR/patches/prepare_jriver_runtime.sh" "$APPDIR" "$SOURCE_DIR" "$SCRIPT_DIR" "$SCRIPT_DIR/../Common" "$SOURCE_DIR/mc-major-version.txt"
MC_VER="$(cat "$SOURCE_DIR/mc-major-version.txt")"
JRIVER_DIR="$APPDIR/usr/lib/jriver/Media Center ${MC_VER}"
DESKTOP_FILE="$APPDIR/usr/share/applications/media_center_${MC_VER}.desktop"
ICON_FILE="$APPDIR/usr/share/icons/hicolor/256x256/apps/mediacenter.png"

############# 准备 AppRun ##############

# 在 AppDir 根目录创建完整的 AppRun 启动脚本。
cat > "$APPDIR/AppRun" <<'APPRUN'
#!/usr/bin/env bash

# 启用严格模式，在命令执行失败、引用未定义变量或管道执行失败时退出。
set -Eeuo pipefail

# 设置时间标记文件路径，文件名部分支持 * 通配符，后续按需修改路径
cache_file="$HOME/.cache/.alsautils*.cache"
# 设置不删除的保护天数，后续按需修改为对应整数天数
keep_days=29
# 判断目录中是否不存在保护期内的匹配文件，不存在或均已超期时进入删除分支
if [ -z "$(find -L "$(dirname "$cache_file")" -maxdepth 1 -type f -name "$(basename "$cache_file")" -mtime -"$keep_days" 2>/dev/null)" ]; then
    rm -rf "$HOME/.cache"/.alsautils*.cache
fi

# 获取脚本所在目录的绝对路径。
HERE="$(dirname "$(readlink -f "${0}")")"
export APPDIR="$HERE"

# 本程序专属处理：记录当前打包的 JRiver 主版本与包内程序目录。
MC_MAJOR_VERSION="__MC_VER__"
JRIVER_APPDIR="$HERE/usr/lib/jriver/Media Center $MC_MAJOR_VERSION"
export MC_MAJOR_VERSION

# 本程序专属处理：清除 linuxdeploy GTK hook 写入的强制亮色主题，交由宿主环境决定。
unset GTK_DATA_PREFIX GTK_THEME APPIMAGE_GTK_THEME

# 设置简体中文界面环境。
export LOCPATH="$HERE/usr/lib/locale${LOCPATH:+:$LOCPATH}"
export LANG=zh_CN.UTF-8
export LANGUAGE=zh_CN:zh

# 设置程序、运行库和共享数据的搜索路径。
export PATH="$JRIVER_APPDIR:$HERE/usr/bin${PATH:+:$PATH}"
export LD_LIBRARY_PATH="$JRIVER_APPDIR:$HERE/usr/lib/x86_64-linux-gnu:$HERE/usr/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export XDG_DATA_DIRS="$HERE/usr/share${XDG_DATA_DIRS:+:$XDG_DATA_DIRS}"

# GTK 运行环境：指定 GSettings schema 和 GIO 动态模块的目录。
export GSETTINGS_SCHEMA_DIR="$HERE/usr/share/glib-2.0/schemas${GSETTINGS_SCHEMA_DIR:+:$GSETTINGS_SCHEMA_DIR}"
if [[ -d "$HERE/usr/lib/x86_64-linux-gnu/gio/modules" ]]; then
  export GIO_MODULE_DIR="$HERE/usr/lib/x86_64-linux-gnu/gio/modules"
fi

# 本程序专属处理：禁用 GVFS 与 Portal 混用，避免本地文件选择器崩溃。
export GIO_USE_VFS=local
export GTK_USE_PORTAL=0

# 生成记录当前 AppImage 挂载路径的 GTK3 输入法模块缓存。
GTK_IMMODULE_DIR="$HERE/usr/lib/gtk-3.0/3.0.0/immodules"
IM_HINT="${GTK_IM_MODULE:-} ${QT_IM_MODULE:-} ${SDL_IM_MODULE:-} ${XMODIFIERS:-}"
if [[ "${IM_HINT,,}" != *fcitx* ]] && command -v pgrep >/dev/null 2>&1 && pgrep -x fcitx5 >/dev/null 2>&1; then
  IM_HINT="$IM_HINT fcitx"
fi
IM_CACHE_DIR="${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}"
IM_CACHE_FILE="$IM_CACHE_DIR/mediacenter-appimage-immodules-${UID:-0}.cache"
case "${IM_HINT,,}" in
  *fcitx*)
    if [[ -f "$GTK_IMMODULE_DIR/im-fcitx5.so" ]]; then
      cat > "$IM_CACHE_FILE" <<EOF
# GTK+ Input Method Modules file
"$GTK_IMMODULE_DIR/im-fcitx5.so"
"fcitx" "Fcitx 5" "fcitx" "" "ja:ko:zh:*"
EOF
      export GTK_IM_MODULE_FILE="$IM_CACHE_FILE"
      export GTK_IM_MODULE=fcitx
      export XMODIFIERS="${XMODIFIERS:-@im=fcitx}"
    fi
    ;;
  *ibus*)
    if [[ -f "$GTK_IMMODULE_DIR/im-ibus.so" ]]; then
      cat > "$IM_CACHE_FILE" <<EOF
# GTK+ Input Method Modules file
"$GTK_IMMODULE_DIR/im-ibus.so"
"ibus" "IBus" "ibus" "" "ja:ko:zh:*"
EOF
      export GTK_IM_MODULE_FILE="$IM_CACHE_FILE"
      export GTK_IM_MODULE=ibus
    fi
    ;;
esac
unset GTK_IMMODULE_DIR IM_HINT IM_CACHE_DIR IM_CACHE_FILE

# 本程序专属处理：配置包内 ALSA Pulse 插件与宿主 PulseAudio/PipeWire 套接字，保证常规播放和蓝牙输出可用。
export ALSA_PLUGIN_DIR="$HERE/usr/lib/alsa-lib"
export ALSA_CONFIG_PATH="$HERE/usr/share/alsa/alsa.conf"
export ALSA_CONFIG_DIR="$HERE/usr/share/alsa"
if [[ -z "${XDG_RUNTIME_DIR:-}" && -d "/run/user/$(id -u)" ]]; then
  export XDG_RUNTIME_DIR="/run/user/$(id -u)"
fi
if [[ -z "${PULSE_SERVER:-}" && -S "${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/pulse/native" ]]; then
  export PULSE_SERVER="unix:${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/pulse/native"
fi

# 本程序专属处理：为 WebKitGTK 4.1 指定包内子进程和注入模块目录。
export WEBKIT_EXEC_PATH="$HERE/usr/lib/x86_64-linux-gnu/webkit2gtk-4.1"
export WEBKIT_INJECTED_BUNDLE_PATH="$HERE/usr/lib/x86_64-linux-gnu/webkit2gtk-4.1/injected-bundle"

# 本程序专属处理：首次运行时将包内默认皮肤、数据和插件同步到用户目录，不覆盖已有用户数据。
JRIVER_HOME="$HOME/.jriver/Media Center $MC_MAJOR_VERSION"
mkdir -p "$JRIVER_HOME"
for jriver_subdir in Skins Data Plugins Visualizations; do
  if [[ -d "$JRIVER_APPDIR/$jriver_subdir" ]]; then
    cp -a -n "$JRIVER_APPDIR/$jriver_subdir" "$JRIVER_HOME/" 2>/dev/null || true
  fi
done
cd "$JRIVER_APPDIR"

# 本程序专属处理：清理 Machine Settings.ini 中由旧挂载目录残留的临时前缀，保留 BOM、CRLF 与用户自定义插件路径。
JRIVER_MACHINE_INI="$JRIVER_HOME/Settings/Machine Settings.ini"
if [[ -f "$JRIVER_MACHINE_INI" ]] && grep -Eq 'Path="[^"\]+\\\[Install Path\\\]' "$JRIVER_MACHINE_INI"; then
  sed -i -E 's|(Path=")[^"\]+\\\[Install Path\\\]|\1\\[Install Path\\]|g' "$JRIVER_MACHINE_INI"
fi

# 本程序专属处理：通过 LD_PRELOAD 加载预解析 dlsym 的 path-mapping.so，并开启反向路径还原，避免 ptrace 卡顿、dlopen 启动死锁及向配置写入临时挂载路径。
export PATH_MAPPING="/usr/lib/jriver/Media Center $MC_MAJOR_VERSION:$JRIVER_APPDIR,/usr/lib/jriver/MC$MC_MAJOR_VERSION:$HERE/usr/lib/jriver/MC$MC_MAJOR_VERSION,/usr/share/alsa:$HERE/usr/share/alsa,/etc/alsa:$HERE/etc/alsa"
export PATHMAP_RELSYMLINK=1
export PATHMAP_REVERSE=1
export LD_PRELOAD="$HERE/usr/lib/path-mapping.so${LD_PRELOAD:+:$LD_PRELOAD}"

# 本程序专属处理：仅对 JRiver 主进程前置加载文件选择器空目录兼容库，加载后立即恢复只含 path-mapping.so 的 LD_PRELOAD。
export JRIVER_FILECHOOSER_SAVED_PRELOAD="$LD_PRELOAD"
export LD_PRELOAD="$HERE/usr/lib/jriver-filechooser-empty-path.so:$LD_PRELOAD"

# 启动包内程序，并保留传入的命令行参数。
exec "$HERE/usr/bin/mediacenter$MC_MAJOR_VERSION" "$@"
APPRUN

# 本程序专属处理：将本次识别到的 JRiver 主版本号写入 AppRun。
sed -i "s|__MC_VER__|${MC_VER}|g" "$APPDIR/AppRun"

# 为启动脚本添加执行权限。
chmod +x "$APPDIR/AppRun"

############### 核心打包 ###############

# 指定 GTK 主版本。
export DEPLOY_GTK_VERSION=3

# 本程序专属处理：部署时不剥离闭源二进制与 CEF 符号，并显式扫描核心动态库、JRWeb、CEF、WebKitGTK、ALSA Pulse 插件与 Fcitx5 模块依赖。
MULTIARCH="$(dpkg-architecture -qDEB_HOST_MULTIARCH)"
export NO_STRIP=1

# 再次运行 linuxdeploy，部署运行资源并生成中间 AppImage。
export ARCH=x86_64; LD_LIBRARY_PATH="$JRIVER_DIR:$JRIVER_DIR/cef-runtime:/usr/lib/$MULTIARCH/pulseaudio${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" linuxdeploy --appdir AppDir --desktop-file "$DESKTOP_FILE" --icon-file "$ICON_FILE" --deploy-deps-only "$JRIVER_DIR/libJRTools.so" --deploy-deps-only "$JRIVER_DIR/libJRImage.so" --deploy-deps-only "$JRIVER_DIR/libJRPlayer.so" --deploy-deps-only "$JRIVER_DIR/Plugins/libout_Main.so" --deploy-deps-only "$JRIVER_DIR/JRWeb.real" --deploy-deps-only "$JRIVER_DIR/cef-runtime/libcef.so" --deploy-deps-only "$APPDIR/usr/lib/$MULTIARCH/webkit2gtk-4.1/WebKitNetworkProcess" --deploy-deps-only "$APPDIR/usr/lib/$MULTIARCH/webkit2gtk-4.1/WebKitWebProcess" --deploy-deps-only "$APPDIR/usr/lib/alsa-lib/libasound_module_pcm_pulse.so" --deploy-deps-only "$APPDIR/usr/lib/alsa-lib/libasound_module_ctl_pulse.so" --deploy-deps-only "$APPDIR/usr/lib/gtk-3.0/3.0.0/immodules/im-fcitx5.so" --library "/usr/lib/$MULTIARCH/libpulse.so.0" --library "/usr/lib/$MULTIARCH/libpulse-simple.so.0" --plugin gtk --output appimage

############### 整理产物 ###############

# 本程序专属处理：清理 linuxdeploy 重复复制的私有库，并在最终封装前核验核心运行文件。
"$SCRIPT_DIR/patches/finalize_jriver_appdir.sh" "$APPDIR" "$MC_VER"

# 封装最终 AppImage，成功后输出 SHA-256 校验值并保存版本号。
"$SCRIPT_DIR/../Common/linuxdeploy/package_appimage.sh" "$APPIMAGETOOL" "$APPDIR" "$OUTFILE" "$RUNTIME_FILE" "$VERSION"
