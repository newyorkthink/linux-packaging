#!/usr/bin/env bash

# 命令失败、用了没定义的变量，或管道里任一命令失败，就退出。
set -Eeuo pipefail

# 切到脚本所在目录，后面的 AppDir 和 dist 都写在这里。
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# 打包工具。GTK、输入法不要塞进这一行。
"$SCRIPT_DIR/../Common/arch/install_packages.sh" --base
# 安装官方软件包及运行依赖。
"$SCRIPT_DIR/../Common/arch/install_packages.sh" "pcmanfm-qt" fcitx5-qt qt6ct kvantum lxqt-qtplugin qt6-svg breeze-icons lxqt-menu-data appimage-thumbnailer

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

# 读取本次打包使用的版本。
VERSION="$("$SCRIPT_DIR/../Common/build/read_app_version.sh" pacman "pcmanfm-qt")"

# 收集程序及其运行依赖。
quick-sharun /usr/bin/pcmanfm-qt /usr/bin/appimage-thumbnailer /usr/share/pcmanfm-qt /usr/share/libfm-qt6

# 本程序专属处理：核验 Qt 6 三项输入上下文插件已收入 AppDir，不强制覆盖宿主语言或输入法变量。
for qt6_im in \
  libcomposeplatforminputcontextplugin.so \
  libfcitx5platforminputcontextplugin.so \
  libibusplatforminputcontextplugin.so; do
  find AppDir -path '*/qt6/plugins/platforminputcontexts/*' -name "$qt6_im" | grep -q . || {
    echo "错误：AppDir 中缺少 Qt 6 输入上下文插件 $qt6_im。" >&2
    exit 1
  }
done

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

# 本程序专属处理：为未配置用户设置的精简桌面提供 breeze 回退图标主题，避免默认回退到缺失的 oxygen。
cat > AppDir/etc/xdg/pcmanfm-qt/default/settings.conf <<'CONF'
[System]
FallbackIconThemeName=breeze
CONF

# 本仓库兼容处理：写入启动 hook，配置包内资源搜索路径与默认 Qt 平台主题。
mkdir -p AppDir/bin
cat > AppDir/bin/90-pcmanfm-qt-runtime.hook <<'HOOK'
#!/bin/sh

# 优先搜索包内图标和缩略图数据。
export XDG_DATA_DIRS="$APPDIR/share:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
# 在系统配置搜索路径末尾追加包内默认配置。
export XDG_CONFIG_DIRS="${XDG_CONFIG_DIRS:-/etc/xdg}:$APPDIR/etc/xdg"

# 未显式指定平台主题时默认启用包内 Qt6ct 插件，读取当前用户的主题配置。
if [ -z "${QT_QPA_PLATFORMTHEME:-}" ]; then
  export QT_QPA_PLATFORMTHEME=qt6ct
fi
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
