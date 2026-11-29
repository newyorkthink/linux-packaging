#!/usr/bin/env bash

############# 初始化脚本 #############

# 启用严格模式，在命令执行失败、引用未定义变量或管道执行失败时退出。
set -Eeuo pipefail

# 获取脚本所在目录的绝对路径。
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

############# 准备构建目录 #############

# 设置构建路径，并清理、重建当前应用的 source、AppDir 和 dist 目录。
source "$SCRIPT_DIR/../Common/linuxdeploy/prepare_build_workspace.sh" "$SCRIPT_DIR" "winpodx"

############# 准备构建环境 #############

# 安装构建工具和应用所需的依赖包。
"$SCRIPT_DIR/../Common/apt/install_packages.sh" ca-certificates curl libegl1 libgl1 libxcb-shape0 libxkbcommon0

############# 下载打包工具 #############

# 下载并校验最终封装工具及运行时，并设置执行权限。
"$SCRIPT_DIR/../Common/linuxdeploy/prepare_linuxdeploy_tools.sh" --appimagetool "$APPIMAGETOOL" "$RUNTIME_FILE"

############ 下载并准备应用 #############

# 下载并校验最新正式版官方 AppImage，成功后返回版本号。
VERSION="$("$SCRIPT_DIR/../Common/github/download_latest_stable_named_asset.sh" "kernalix7/winpodx" "winpodx-x86_64.AppImage" "$SOURCE_DIR/winpodx-x86_64.AppImage")"

# 解包官方 AppImage 到 AppDir。
"$SCRIPT_DIR/../Common/archive/extract_appimage.sh" "$SOURCE_DIR/winpodx-x86_64.AppImage" "$SOURCE_DIR/extract"
mv "$SOURCE_DIR/extract/squashfs-root" "$APPDIR"

# 本程序专属处理：检查便携 Python 和官方 FreeRDP 客户端的执行权限。
for executable in opt/python/bin/python3 usr/bin/xfreerdp3 usr/bin/wlfreerdp3; do
  [[ -x "$APPDIR/$executable" ]] || { echo "错误：官方 AppImage 缺少可执行文件 $executable。" >&2; exit 1; }
done

# 本程序专属处理：检查官方 FreeRDP 3 核心库。
for library in usr/lib/libfreerdp3.so.3 usr/lib/libfreerdp-client3.so.3 usr/lib/libwinpr3.so.3; do
  [[ -f "$APPDIR/$library" ]] || { echo "错误：官方 AppImage 缺少 $library。" >&2; exit 1; }
done

# 本程序专属处理：提取 Qt 私有 XCB 运行库到 PySide6/Qt/lib，并与 FreeRDP 公共库目录隔离。
QT_ROOT="$(find "$APPDIR/opt/python/lib" -path '*/site-packages/PySide6/Qt' -type d -print -quit)"
[[ -n "$QT_ROOT" && -d "$QT_ROOT/lib" && -f "$QT_ROOT/plugins/platforms/libqxcb.so" ]] || {
  echo "错误：官方 AppImage 缺少 PySide6 Qt/lib 或 xcb 平台插件。" >&2
  exit 1
}
# EGL、GL、glibc 和 FreeRDP 的 X11/XCB 集成库必须继续使用宿主版本。
find "$APPDIR/usr/lib" "$QT_ROOT/lib" -maxdepth 1 \( -name 'libEGL.so*' -o -name 'libGL.so*' -o -name 'libGLX.so*' -o -name 'libGLdispatch.so*' -o -name 'libc.so*' -o -name 'ld-linux*.so*' \) -delete
# 清除公共目录中的 Qt 专用副本，避免 xfreerdp3 通过全局搜索路径加载它们。
find "$APPDIR/usr/lib" -maxdepth 1 \( -name 'libxcb-cursor.so*' -o -name 'libxcb-icccm.so*' -o -name 'libxcb-image.so*' -o -name 'libxcb-keysyms.so*' -o -name 'libxcb-render-util.so*' -o -name 'libxcb-util.so*' -o -name 'libxcb-xkb.so*' -o -name 'libxkbcommon-x11.so*' \) -delete
# 下载并解出供 Qt 使用的 XCB 运行库。
"$SCRIPT_DIR/../Common/apt/download_and_extract_packages.sh" "$SOURCE_DIR/qt-xcb-root" libxcb-cursor0 libxcb-icccm4 libxcb-image0 libxcb-keysyms1 libxcb-render-util0 libxcb-util1 libxcb-xkb1 libxkbcommon-x11-0
for library in libxcb-cursor.so.0 libxcb-icccm.so.4 libxcb-image.so.0 libxcb-keysyms.so.1 libxcb-render-util.so.0 libxcb-util.so.1 libxcb-xkb.so.1 libxkbcommon-x11.so.0; do
  match="$(find "$SOURCE_DIR/qt-xcb-root/usr/lib" -name "$library" \( -type f -o -type l \) -print -quit)"
  [[ -n "$match" ]] || { echo "错误：缺少 Qt 私有运行库 $library。" >&2; exit 1; }
  cp -Lf "$match" "$QT_ROOT/lib/$library"
done

# 本程序专属处理：应用 Pulse/PipeWire-Pulse 音频回退与 AppRun 私有库路径补丁。
python3 "$SCRIPT_DIR/patches/patch_appdir.py" "$APPDIR"
# 用包内 Python 检查补丁后的 RDP 模块语法。
"$APPDIR/opt/python/bin/python3" -m py_compile "$APPDIR"/opt/python/lib/python*/site-packages/winpodx/core/rdp.py
# 恢复 AppRun 的执行权限并检查入口语法。
chmod +x "$APPDIR/AppRun"
sh -n "$APPDIR/AppRun"

# 本程序专属处理：创建托盘子进程可重定位入口并补齐 hicolor 图标与桌面文件。
cat > "$APPDIR/usr/bin/winpodx" <<'WINPODX_WRAPPER'
#!/bin/sh
APPDIR="${APPDIR:-$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)}"
exec "$APPDIR/opt/python/bin/python3" -m winpodx "$@"
WINPODX_WRAPPER
# 设置托盘入口的执行权限并检查语法。
chmod +x "$APPDIR/usr/bin/winpodx"
sh -n "$APPDIR/usr/bin/winpodx"
# 安装 hicolor 主题的 SVG 图标。
install -Dm644 "$APPDIR/opt/python/share/winpodx/data/winpodx-icon.svg" "$APPDIR/usr/share/icons/hicolor/scalable/apps/winpodx.svg"
# 安装应用桌面入口。
install -Dm644 "$APPDIR/opt/python/share/winpodx/data/winpodx.desktop" "$APPDIR/usr/share/applications/winpodx.desktop"

############### 整理产物 ###############

# 封装最终 AppImage，成功后输出 SHA-256 校验值并保存版本号。
"$SCRIPT_DIR/../Common/linuxdeploy/package_appimage.sh" "$APPIMAGETOOL" "$APPDIR" "$OUTFILE" "$RUNTIME_FILE" "$VERSION"
