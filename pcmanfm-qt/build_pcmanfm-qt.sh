#!/usr/bin/env bash

# 命令失败、用了没定义的变量，或管道里任一命令失败，就退出。
set -Eeuo pipefail

# 切到脚本所在目录，后面的 AppDir 和 dist 都写在这里。
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# 打包工具。GTK、输入法不要塞进这一行。
"$SCRIPT_DIR/../Common/arch/install_packages.sh" --base
# 安装官方软件包及运行依赖。
"$SCRIPT_DIR/../Common/arch/install_packages.sh" "pcmanfm-qt" fcitx5-qt qt6ct kvantum lxqt-qtplugin qt6-svg qt6-translations gvfs breeze-icons lxqt-menu-data appimage-thumbnailer

# 清掉上次的打包目录。
"$SCRIPT_DIR/../Common/build/prepare_x86_64_workspace.sh" "$SCRIPT_DIR" --skip-create AppDir dist


# 把当前机器架构传给 quick-sharun。
export ARCH="$(uname -m)"
# 本程序专属处理：优先使用系统安装的 pcmanfm-qt 图标，缺失时回退到 breeze 的 system-file-manager 图标。
ICON=""
for candidate in \
  /usr/share/icons/hicolor/scalable/apps/pcmanfm-qt.svg \
  /usr/share/icons/breeze/apps/48/system-file-manager.svg \
  /usr/share/icons/breeze/places/48/folder.svg; do
  if [[ -f "$candidate" ]]; then
    ICON="$candidate"
    break
  fi
done
if [[ -z "$ICON" ]]; then
  ICON="$(find /usr/share/icons/hicolor /usr/share/icons/breeze -type f \( -name 'pcmanfm-qt.*' -o -name 'system-file-manager.*' \) 2>/dev/null | sort -r | head -n 1)"
fi
[[ -n "$ICON" && -f "$ICON" ]] || { echo "错误：未找到 pcmanfm-qt 或 system-file-manager 图标文件。" >&2; exit 1; }
export ICON
# 使用系统里装好的桌面入口文件。
export DESKTOP="/usr/share/applications/pcmanfm-qt.desktop"
# 把 AppImage 写到脚本目录下的 dist。
export OUTPATH="$SCRIPT_DIR/dist"
# 固定最终 AppImage 的文件名。
export OUTNAME="pcmanfm-qt.AppImage"
# 包里的真实程序名。
export MAIN_BIN="pcmanfm-qt"
# 官方包依赖 qt6-base，打包时打入 Qt。
export DEPLOY_QT=1
# 本程序专属处理：收集路径映射运行库，运行时由启动 hook 统一映射翻译目录与包内官方 qt6ct 配置。
export PATH_MAPPING='/usr/share/pcmanfm-qt/translations:${SHARUN_DIR}/share/pcmanfm-qt/translations,/usr/share/libfm-qt6/translations:${SHARUN_DIR}/share/libfm-qt6/translations,/usr/share/qt6ct/colors:${SHARUN_DIR}/share/qt6ct/colors'

# 读取本次打包使用的版本。
VERSION="$("$SCRIPT_DIR/../Common/build/read_app_version.sh" pacman "pcmanfm-qt")"

# 收集程序及其运行依赖。
quick-sharun /usr/bin/pcmanfm-qt /usr/bin/appimage-thumbnailer /usr/lib/gio/modules/libgvfsdbus.so /usr/share/pcmanfm-qt /usr/share/libfm-qt6

# 在包里生成中文 locale，运行时不依赖用户机器是否生成过。
mkdir -p AppDir/lib/locale
localedef --no-archive -i zh_CN -f UTF-8 AppDir/lib/locale/zh_CN.utf8
cat >> AppDir/.env <<'ENV'
LANG=zh_CN.UTF-8
LANGUAGE=zh_CN:zh
LC_MESSAGES=zh_CN.UTF-8
LOCPATH=${SHARUN_DIR}/lib/locale
ENV
# 本仓库兼容处理：移除 .env 中静态 PATH_MAPPING，交由启动 hook 统一导出包含包内官方 qt6ct 配置的完整映射。
sed -i '/^PATH_MAPPING=/d' AppDir/.env

# 本程序专属处理：核验 Qt 6 三项输入上下文插件已收入 AppDir，不强制覆盖宿主输入法变量。
for qt6_im in \
  libcomposeplatforminputcontextplugin.so \
  libfcitx5platforminputcontextplugin.so \
  libibusplatforminputcontextplugin.so; do
  find AppDir -path '*/qt6/plugins/platforminputcontexts/*' -name "$qt6_im" | grep -q . || {
    echo "错误：AppDir 中缺少 Qt 6 输入上下文插件 $qt6_im。" >&2
    exit 1
  }
done

# 本程序专属处理：核验官方 Qt 6 平台主题插件 libqt6ct.so 已收入 AppDir。
find AppDir -path '*/qt6/plugins/platformthemes/*' -name 'libqt6ct.so' | grep -q . || {
  echo "错误：AppDir 中缺少 Qt 6 平台主题插件 libqt6ct.so。" >&2
  exit 1
}

# 本程序专属处理：核验 GVFS 客户端 GIO 模块及其运行库已收入 AppDir，并刷新包内模块缓存。
[[ -f AppDir/lib/gio/modules/libgvfsdbus.so ]] || {
  echo "错误：AppDir/lib/gio/modules 中缺少 libgvfsdbus.so。" >&2
  exit 1
}
find AppDir/lib -name 'libgvfscommon.so*' | grep -q . || {
  echo "错误：AppDir/lib 中缺少 libgvfscommon.so。" >&2
  exit 1
}
if command -v gio-querymodules >/dev/null 2>&1; then
  gio-querymodules AppDir/lib/gio/modules
fi

# 本程序专属处理：核验应用中文翻译并补齐 Qt 6 简体中文翻译与 qt.conf 路径。
for qm_file in \
  AppDir/share/pcmanfm-qt/translations/pcmanfm-qt_zh_CN.qm \
  AppDir/share/libfm-qt6/translations/libfm-qt_zh_CN.qm; do
  [[ -s "$qm_file" ]] || {
    echo "错误：AppDir 中缺少中文翻译文件 $qm_file。" >&2
    exit 1
  }
done
mkdir -p AppDir/share/qt6/translations
for qt_qm in qt_zh_CN.qm qtbase_zh_CN.qm; do
  [[ -s "/usr/share/qt6/translations/$qt_qm" ]] || {
    echo "错误：构建环境缺少 Qt 6 简体中文翻译 /usr/share/qt6/translations/$qt_qm。" >&2
    exit 1
  }
  cp -a -- "/usr/share/qt6/translations/$qt_qm" AppDir/share/qt6/translations/
done
[[ -f AppDir/bin/qt.conf ]] || {
  echo "错误：AppDir/bin/qt.conf 不存在，无法配置 Qt 6 翻译路径。" >&2
  exit 1
}
QT_PREFIX="$(awk -F '=' '/^[[:space:]]*Prefix[[:space:]]*=/{gsub(/^[[:space:]]+|[[:space:]]+$/, "", $2); print $2; exit}' AppDir/bin/qt.conf)"
[[ -n "$QT_PREFIX" ]] || QT_PREFIX="."
QT_TRANSLATIONS_REL="$(realpath --relative-to="AppDir/bin/$QT_PREFIX" AppDir/share/qt6/translations)"
if grep -Eq '^[[:space:]]*Translations[[:space:]]*=' AppDir/bin/qt.conf; then
  sed -i -E "s|^[[:space:]]*Translations[[:space:]]*=.*$|Translations = $QT_TRANSLATIONS_REL|" AppDir/bin/qt.conf
else
  [[ -z "$(tail -c 1 AppDir/bin/qt.conf)" ]] || printf '\n' >> AppDir/bin/qt.conf
  printf 'Translations = %s\n' "$QT_TRANSLATIONS_REL" >> AppDir/bin/qt.conf
fi
if [[ -d AppDir/shared/bin ]]; then
  SHARED_QT_PREFIX="$(realpath --relative-to=AppDir/shared/bin "AppDir/bin/$QT_PREFIX")"
  cp -a -- AppDir/bin/qt.conf AppDir/shared/bin/qt.conf
  sed -i -E "s|^[[:space:]]*Prefix[[:space:]]*=.*$|Prefix = $SHARED_QT_PREFIX|" AppDir/shared/bin/qt.conf
fi

# 本仓库兼容处理：确保包内包含文泉驿微米黑字体，并写入保留宿主配置且追加包内字体的 Fontconfig 配置。
if [[ ! -s AppDir/share/fonts/wenquanyi/wqy-microhei/wqy-microhei.ttc ]]; then
  [[ -s /usr/share/fonts/wenquanyi/wqy-microhei/wqy-microhei.ttc ]] || {
    echo "错误：构建环境缺少文泉驿微米黑字体。" >&2
    exit 1
  }
  mkdir -p AppDir/share/fonts/wenquanyi/wqy-microhei
  cp -a -- /usr/share/fonts/wenquanyi/wqy-microhei/wqy-microhei.ttc AppDir/share/fonts/wenquanyi/wqy-microhei/
fi
mkdir -p AppDir/etc/fonts
cat > AppDir/etc/fonts/pcmanfm-qt-fonts.conf <<'FONTS'
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
<fontconfig>
  <include ignore_missing="yes">/etc/fonts/fonts.conf</include>
  <dir prefix="relative">../../share/fonts</dir>
</fontconfig>
FONTS

# 本程序专属处理：补齐 breeze、breeze-dark 和 hicolor 图标主题及 MIME 数据库。
mkdir -p AppDir/share/icons AppDir/share/thumbnailers AppDir/etc/xdg/pcmanfm-qt/default
# 复制图标主题并保留符号链接。
cp -a -- /usr/share/icons/breeze /usr/share/icons/breeze-dark /usr/share/icons/hicolor AppDir/share/icons/
[[ -d /usr/share/mime ]] && cp -a /usr/share/mime AppDir/share/

# 本程序专属处理：补齐 Applications 和“打开方式 → 其他应用程序”使用的菜单数据。
mkdir -p AppDir/etc/xdg/menus AppDir/share/desktop-directories
# 复制 LXQt 会话内外使用的两个菜单定义。
cp -a -- /etc/xdg/menus/lxqt-applications-fm.menu /etc/xdg/menus/lxqt-applications.menu AppDir/etc/xdg/menus/
# 复制 LXQt 菜单分类的名称、翻译和图标定义。
cp -a -- /usr/share/desktop-directories/lxqt-*.directory AppDir/share/desktop-directories/

# 本仓库兼容处理：将 KDE 的 48px 目录 MIME 图标修复应用于缺少该图标的包内主题。
for theme_dir in AppDir/share/icons/breeze AppDir/share/icons/breeze-dark; do
  theme_index="$theme_dir/index.theme"
  directory_icon="$theme_dir/mimetypes/48/inode-directory.svg"

  # 跳过没有可用源图标或已存在目标条目的主题。
  if [[ ! -f "$theme_dir/places/48/folder.svg" || ! -f "$theme_index" || -e "$directory_icon" || -L "$directory_icon" ]]; then
    continue
  fi

  # 在已知的旧版目录列表中按上游顺序插入 48px 条目。
  if ! grep -Eq '^Directories=([^,]+,)*mimetypes/48(,|$)' "$theme_index"; then
    if ! grep -Eq '^Directories=([^,]+,)*mimetypes/32,mimetypes/64(,|$)' "$theme_index"; then
      continue
    fi
    sed -i '/^Directories=/s#mimetypes/32,mimetypes/64#mimetypes/32,mimetypes/48,mimetypes/64#' "$theme_index"
  fi

  # 补齐上游定义的 48px 目录节。
  if ! grep -Fxq '[mimetypes/48]' "$theme_index"; then
    printf '\n[mimetypes/48]\nSize=48\nContext=MimeTypes\nType=Fixed\n' >> "$theme_index"
  fi

  # 创建 48px MIME 图标目录。
  mkdir -p -- "$theme_dir/mimetypes/48"
  # 按 KDE 上游的相对路径引用同主题的文件夹图标。
  ln -s -- ../../places/48/folder.svg "$directory_icon"
  # 移除修改后失效的包内图标缓存。
  rm -f -- "$theme_dir/icon-theme.cache"
done

# 本程序专属处理：原样复制 Arch 官方 qt6ct 软件包自带的 darker.conf 配色，并写入指向该官方配色的默认 qt6ct.conf。
[[ -s /usr/share/qt6ct/colors/darker.conf ]] || {
  echo "错误：构建环境缺少官方 qt6ct 配色文件 /usr/share/qt6ct/colors/darker.conf。" >&2
  exit 1
}
mkdir -p AppDir/share/qt6ct/colors AppDir/etc/xdg/qt6ct
cp -a -- /usr/share/qt6ct/colors/darker.conf AppDir/share/qt6ct/colors/
cat > AppDir/etc/xdg/qt6ct/qt6ct.conf <<'QT6CT_CONF'
[Appearance]
color_scheme_path=/usr/share/qt6ct/colors/darker.conf
custom_palette=true
icon_theme=breeze-dark
standard_dialogs=default
style=Fusion
QT6CT_CONF

# 本程序专属处理：为未配置用户设置的精简桌面提供官方 breeze-dark 回退图标主题，匹配默认深色外观并避免回退到缺失的 oxygen。
cat > AppDir/etc/xdg/pcmanfm-qt/default/settings.conf <<'CONF'
[System]
FallbackIconThemeName=breeze-dark
CONF

# 本仓库兼容处理：编译并放入外部子进程宿主环境还原预加载库，避免包内语言、字体配置及 XDG/Qt6ct 变量泄漏给外部终端或宿主程序。
mkdir -p AppDir/lib/sharun-preload
gcc -std=c11 -O2 -fPIC -shared -Wall -Wextra -Werror -o AppDir/lib/sharun-preload/pcmanfm-qt-host-env.so "$SCRIPT_DIR/patches/restore_host_env.c" -ldl
[[ -s AppDir/lib/sharun-preload/pcmanfm-qt-host-env.so ]] || {
  echo "错误：AppDir/lib/sharun-preload/pcmanfm-qt-host-env.so 未生成。" >&2
  exit 1
}

# 本仓库兼容处理：写入启动 hook，保存宿主原环境变量并配置包内资源搜索路径、字体兜底、GIO 模块与标准 qt6ct 主题。
mkdir -p AppDir/bin
cat > AppDir/bin/90-pcmanfm-qt-runtime.hook <<'HOOK'
#!/bin/sh

# 在改写包内运行环境前保存宿主原值，供 pcmanfm-qt-host-env.so 启动外部终端或宿主程序时还原。
export PCMANFM_HOST_ENV_SAVED=1
if [ "${LANG+set}" = set ]; then
  export PCMANFM_HOST_LANG="$LANG"
else
  unset PCMANFM_HOST_LANG
fi
if [ "${LANGUAGE+set}" = set ]; then
  export PCMANFM_HOST_LANGUAGE="$LANGUAGE"
else
  unset PCMANFM_HOST_LANGUAGE
fi
if [ "${LC_MESSAGES+set}" = set ]; then
  export PCMANFM_HOST_LC_MESSAGES="$LC_MESSAGES"
else
  unset PCMANFM_HOST_LC_MESSAGES
fi
if [ "${FONTCONFIG_FILE+set}" = set ]; then
  export PCMANFM_HOST_FONTCONFIG_FILE="$FONTCONFIG_FILE"
else
  unset PCMANFM_HOST_FONTCONFIG_FILE
fi
if [ "${QT_QPA_PLATFORMTHEME+set}" = set ]; then
  export PCMANFM_HOST_QT_QPA_PLATFORMTHEME="$QT_QPA_PLATFORMTHEME"
else
  unset PCMANFM_HOST_QT_QPA_PLATFORMTHEME
fi
if [ "${QT_STYLE_OVERRIDE+set}" = set ]; then
  export PCMANFM_HOST_QT_STYLE_OVERRIDE="$QT_STYLE_OVERRIDE"
else
  unset PCMANFM_HOST_QT_STYLE_OVERRIDE
fi
if [ "${XDG_DATA_DIRS+set}" = set ]; then
  export PCMANFM_HOST_XDG_DATA_DIRS="$XDG_DATA_DIRS"
else
  unset PCMANFM_HOST_XDG_DATA_DIRS
fi
if [ "${XDG_CONFIG_DIRS+set}" = set ]; then
  export PCMANFM_HOST_XDG_CONFIG_DIRS="$XDG_CONFIG_DIRS"
else
  unset PCMANFM_HOST_XDG_CONFIG_DIRS
fi

# 优先搜索包内图标和缩略图数据。
export XDG_DATA_DIRS="$APPDIR/share:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
# 在系统配置搜索路径末尾追加包内默认配置。
export XDG_CONFIG_DIRS="${XDG_CONFIG_DIRS:-/etc/xdg}:$APPDIR/etc/xdg"

# 未显式指定字体配置时加载包内字体配置，保留宿主字体并补充包内中文字体兜底。
if [ -z "${FONTCONFIG_FILE:-}" ] && [ -f "$APPDIR/etc/fonts/pcmanfm-qt-fonts.conf" ]; then
  export FONTCONFIG_FILE="$APPDIR/etc/fonts/pcmanfm-qt-fonts.conf"
fi

# 指向包内 GIO 模块目录，避免加载宿主机不兼容模块并启用包内 GVFS 客户端。
if [ -d "$APPDIR/lib/gio/modules" ]; then
  export GIO_MODULE_DIR="$APPDIR/lib/gio/modules"
fi

# 统一启用包内 Qt6ct 插件并在进程内映射到包内官方 darker 配置，确保宿主机与虚拟机任意环境外观完全一致且不改写用户配置。
unset QT_STYLE_OVERRIDE
export QT_QPA_PLATFORMTHEME=qt6ct
_qt6ct_cfg_root="${XDG_CONFIG_HOME:-$HOME/.config}"
_qt6ct_user_dir="${_qt6ct_cfg_root%/}/qt6ct"
export PATH_MAPPING="/usr/share/pcmanfm-qt/translations:${APPDIR}/share/pcmanfm-qt/translations,/usr/share/libfm-qt6/translations:${APPDIR}/share/libfm-qt6/translations,/usr/share/qt6ct/colors:${APPDIR}/share/qt6ct/colors,${_qt6ct_user_dir}:${APPDIR}/etc/xdg/qt6ct"
unset _qt6ct_cfg_root _qt6ct_user_dir
HOOK
chmod +x AppDir/bin/90-pcmanfm-qt-runtime.hook

# 本仓库兼容处理：写入相对命令名的 AppImage 缩略图描述文件，运行期通过包内 PATH 与 XDG_DATA_DIRS 调用。
cat > AppDir/share/thumbnailers/appimage-thumbnailer.thumbnailer <<'THUMB'
[Thumbnailer Entry]
TryExec=appimage-thumbnailer
Exec=appimage-thumbnailer %i %o %s
MimeType=application/vnd.appimage;application/x-iso9660-appimage;application/x-appimage;
THUMB

# 把 AppDir 打成 AppImage。
quick-sharun --make-appimage

# 打包成功后用公共脚本记下版本。
"$SCRIPT_DIR/../Common/build/save_appimage_version.sh" "dist/pcmanfm-qt.AppImage" "$VERSION" dist/version.txt
