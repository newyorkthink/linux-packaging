#!/usr/bin/env bash

# 启用严格模式，在命令执行失败、引用未定义变量或管道执行失败时退出。
set -Eeuo pipefail

# 校验构建期运行环境准备参数。
if [[ $# -ne 5 ]]; then
  echo "用法：$0 <AppDir> <source 目录> <应用目录> <Common 目录> <主版本输出文件>" >&2
  exit 2
fi

APPDIR="$(cd -- "$1" && pwd -P)"
SOURCE_DIR="$(cd -- "$2" && pwd -P)"
APP_SCRIPT_DIR="$(cd -- "$3" && pwd -P)"
COMMON_DIR="$(cd -- "$4" && pwd -P)"
MC_VER_OUT="$5"
MULTIARCH="$(dpkg-architecture -qDEB_HOST_MULTIARCH)"

[[ "$APPDIR" != / && "$SOURCE_DIR" != / ]] || {
  echo "错误：禁止将根目录作为 AppDir 或 source 目录。" >&2
  exit 2
}

# 自动识别官方 DEB 中的 JRiver 主版本号（例如 36，未来大版本升级自动适配 37）。
mapfile -t MC_BINS < <(find "$APPDIR/usr/bin" -maxdepth 1 -type f -regextype posix-extended -regex '.*/mediacenter[0-9]+' -printf '%f\n' | sort)
if (( ${#MC_BINS[@]} != 1 )); then
  echo "错误：无法从解包结果识别唯一的 mediacenterN 主程序：${MC_BINS[*]:-无}" >&2
  exit 1
fi
MC_VER="${MC_BINS[0]#mediacenter}"
JRIVER_DIR="$APPDIR/usr/lib/jriver/Media Center ${MC_VER}"
if [[ ! "$MC_VER" =~ ^[0-9]+$ || ! -d "$JRIVER_DIR" ]]; then
  echo "错误：识别到 MC${MC_VER}，但程序目录不完整：$JRIVER_DIR" >&2
  exit 1
fi
printf '%s\n' "$MC_VER" > "$MC_VER_OUT"

# 清理 DEB 中仅用于系统级安装的残留目录，并移除辅助安装器 desktop 避免干扰主入口识别。
rm -rf -- "$APPDIR/etc/security" "$APPDIR/etc/apt"
rm -f -- "$APPDIR/usr/share/applications/media_center_packageinstaller_${MC_VER}.desktop"

# 将程序目录内指向宿主 /usr/bin 的绝对软链接改为包内相对链接。
if [[ -L "$JRIVER_DIR/mediacenter${MC_VER}" ]]; then
  ln -sfn "../../../bin/mediacenter${MC_VER}" "$JRIVER_DIR/mediacenter${MC_VER}"
fi

# 保证 MC<N> 相对符号链接指向同级 Media Center <N> 目录。
ln -sfn "Media Center ${MC_VER}" "$APPDIR/usr/lib/jriver/MC${MC_VER}"

# 通过公共 GitHub 入口下载 VHSgunzo/pathmap 默认分支源码，编译启用启动期预解析 dlsym 的 LD_PRELOAD 映射库 path-mapping.so。
PATHMAP_ARCHIVE="$SOURCE_DIR/pathmap.tar.gz"
PATHMAP_EXTRACT_DIR="$SOURCE_DIR/pathmap-src"
rm -rf -- "$PATHMAP_ARCHIVE" "$PATHMAP_EXTRACT_DIR"
"$COMMON_DIR/github/download_default_branch_source.sh" VHSgunzo/pathmap "$PATHMAP_ARCHIVE" >/dev/null
"$COMMON_DIR/archive/extract_archive.sh" "$PATHMAP_ARCHIVE" "$PATHMAP_EXTRACT_DIR"
PATHMAP_SRC_DIR="$(find "$PATHMAP_EXTRACT_DIR" -mindepth 1 -maxdepth 1 -type d -print -quit)"
[[ -n "$PATHMAP_SRC_DIR" && -f "$PATHMAP_SRC_DIR/Makefile" && -f "$PATHMAP_SRC_DIR/path-mapping.c" ]] || {
  echo "错误：pathmap 源码目录结构异常：$PATHMAP_EXTRACT_DIR" >&2
  exit 1
}
if ! make -C "$PATHMAP_SRC_DIR" path-mapping.so; then
  make -C "$PATHMAP_SRC_DIR"
fi
[[ -s "$PATHMAP_SRC_DIR/path-mapping.so" ]] || {
  echo "错误：未生成初版 path-mapping.so：$PATHMAP_SRC_DIR" >&2
  exit 1
}

# 提取 path-mapping.so 导出的全部函数符号并按字节序排序，在启动期单线程预解析 RTLD_NEXT，避免 dlopen 构造函数子线程死锁。
nm -D --defined-only -P "$PATHMAP_SRC_DIR/path-mapping.so" \
  | awk '$2 == "T" { sym = $1; sub(/@.*/, "", sym); if (sym ~ /^[A-Za-z_][A-Za-z0-9_]*$/) print sym }' \
  | LC_ALL=C sort -u \
  | awk '{ printf "    {\"%s\", NULL},\n", $0 }' > "$PATHMAP_SRC_DIR/pathmap-eager-symbols.h"
EAGER_SYMBOL_COUNT="$(wc -l < "$PATHMAP_SRC_DIR/pathmap-eager-symbols.h")"
if (( EAGER_SYMBOL_COUNT < 50 )); then
  echo "错误：从 path-mapping.so 提取到的待预解析符号数量异常（$EAGER_SYMBOL_COUNT）。" >&2
  exit 1
fi

# 在临时源码 path-mapping.c 注入预解析头文件后重编译，并校验 dlsym@plt 调用点已收敛。
cp -f -- "$APP_SCRIPT_DIR/patches/pathmap-eager-dlsym.h" "$PATHMAP_SRC_DIR/pathmap-eager-dlsym.h"
if grep -Eq '^[[:space:]]*#[[:space:]]*include[[:space:]]*<dlfcn\.h>' "$PATHMAP_SRC_DIR/path-mapping.c"; then
  awk '
    !inserted && /^[ \t]*#[ \t]*include[ \t]*<dlfcn\.h>/ {
      print
      print "#include \"pathmap-eager-dlsym.h\""
      inserted = 1
      next
    }
    { print }
  ' "$PATHMAP_SRC_DIR/path-mapping.c" > "$PATHMAP_SRC_DIR/path-mapping.c.tmp"
elif grep -Eq '^[[:space:]]*#[[:space:]]*include[[:space:]]*"pathmap_common\.h"' "$PATHMAP_SRC_DIR/path-mapping.c"; then
  awk '
    !inserted && /^[ \t]*#[ \t]*include[ \t]*"pathmap_common\.h"/ {
      print
      print "#include \"pathmap-eager-dlsym.h\""
      inserted = 1
      next
    }
    { print }
  ' "$PATHMAP_SRC_DIR/path-mapping.c" > "$PATHMAP_SRC_DIR/path-mapping.c.tmp"
else
  echo "错误：无法在 path-mapping.c 中定位预解析头文件注入点。" >&2
  exit 1
fi
mv -f -- "$PATHMAP_SRC_DIR/path-mapping.c.tmp" "$PATHMAP_SRC_DIR/path-mapping.c"
rm -f -- "$PATHMAP_SRC_DIR/path-mapping.so" "$PATHMAP_SRC_DIR"/*.o
if ! make -C "$PATHMAP_SRC_DIR" path-mapping.so; then
  make -C "$PATHMAP_SRC_DIR"
fi
[[ -s "$PATHMAP_SRC_DIR/path-mapping.so" ]] || {
  echo "错误：未生成预解析版 path-mapping.so：$PATHMAP_SRC_DIR" >&2
  exit 1
}
DLSYM_CALL_COUNT="$(objdump -d "$PATHMAP_SRC_DIR/path-mapping.so" | grep -Ec '\b(call|callq|jmp|jmpq)[[:space:]].*<dlsym@plt>' || true)"
if (( DLSYM_CALL_COUNT < 1 || DLSYM_CALL_COUNT > 4 )); then
  echo "错误：预解析补丁未按预期生效，path-mapping.so 中仍有 $DLSYM_CALL_COUNT 处 dlsym@plt 调用。" >&2
  exit 1
fi
install -Dm755 "$PATHMAP_SRC_DIR/path-mapping.so" "$APPDIR/usr/lib/path-mapping.so"

# 从 libJRCEFWeb.so（36.0.51+）或 JRWeb 自动提取精确匹配的 CEF ABI 版本，并经公共入口拉取官方 minimal 运行库。
CEF_VERSION=""
for cef_probe in "$JRIVER_DIR/libJRCEFWeb.so" "$JRIVER_DIR/JRWeb"; do
  if [[ -f "$cef_probe" ]]; then
    CEF_VERSION="$(strings "$cef_probe" | sed -n 's#.*cef_binary_\([^/]*\)_linux64/.*#\1#p' | sed -n '1p')"
    if [[ -n "$CEF_VERSION" ]]; then
      break
    fi
  fi
done
if [[ -z "$CEF_VERSION" ]]; then
  echo "错误：无法从 libJRCEFWeb.so 或 JRWeb 识别精确 CEF 版本。" >&2
  exit 1
fi
echo "检测到 JRiver CEF 运行库版本：$CEF_VERSION"

CEF_VERSION_URL="${CEF_VERSION//+/%2B}"
CEF_URL="https://cef-builds.spotifycdn.com/cef_binary_${CEF_VERSION_URL}_linux64_minimal.tar.bz2"
CEF_ARCHIVE="$SOURCE_DIR/cef-runtime.tar.bz2"
CEF_EXTRACT_DIR="$SOURCE_DIR/cef-runtime"
rm -rf -- "$CEF_ARCHIVE" "$CEF_EXTRACT_DIR"
"$COMMON_DIR/download/download_file.sh" "$CEF_URL" "$CEF_ARCHIVE"
"$COMMON_DIR/archive/extract_archive.sh" "$CEF_ARCHIVE" "$CEF_EXTRACT_DIR"

CEF_ROOT="$(find "$CEF_EXTRACT_DIR" -mindepth 1 -maxdepth 1 -type d -name 'cef_binary_*_linux64_minimal' -print -quit)"
if [[ -z "$CEF_ROOT" || ! -s "$CEF_ROOT/Release/libcef.so" || ! -d "$CEF_ROOT/Resources" ]]; then
  echo "错误：官方 CEF minimal 运行库解包不完整：$CEF_EXTRACT_DIR" >&2
  exit 1
fi
readelf -h "$CEF_ROOT/Release/libcef.so" >/dev/null

# 将 CEF 运行库统一放入 JRiver 私有目录，并在 JRWeb 同级目录建立必需资源的相对软链接。
CEF_PRIVATE_DIR="$JRIVER_DIR/cef-runtime"
rm -rf -- "$CEF_PRIVATE_DIR"
mkdir -p "$CEF_PRIVATE_DIR"
cp -a "$CEF_ROOT/Release/." "$CEF_PRIVATE_DIR/"
cp -a "$CEF_ROOT/Resources/." "$CEF_PRIVATE_DIR/"

# 仅移除 CEF 私有共享库中的 DWARF 调试段，保留动态符号表，显著缩小成品体积且不动 JRiver 本体。
shopt -s nullglob
for cef_so in "$CEF_PRIVATE_DIR"/*.so*; do
  if [[ -f "$cef_so" && ! -L "$cef_so" ]]; then
    strip --strip-debug "$cef_so"
  fi
done
shopt -u nullglob

for cef_resource in \
  chrome_100_percent.pak \
  chrome_200_percent.pak \
  resources.pak \
  icudtl.dat \
  v8_context_snapshot.bin \
  snapshot_blob.bin \
  vk_swiftshader_icd.json \
  locales; do
  if [[ -e "$CEF_PRIVATE_DIR/$cef_resource" ]]; then
    ln -sfn "cef-runtime/$cef_resource" "$JRIVER_DIR/$cef_resource"
  fi
done

# 编译仅对 JRWeb.real 生效的 CEF 退出保护库，避免关闭内嵌浏览器时触发 observer 断言。
mkdir -p "$APPDIR/usr/lib"
gcc -shared -fPIC -O2 -Wall -Wextra -Werror \
  "$APP_SCRIPT_DIR/patches/jriver-cef-shutdown-guard.c" \
  -o "$APPDIR/usr/lib/jriver-cef-shutdown-guard.so" -ldl

# 编译仅对 JRiver 主进程生效的文件选择器空目录兼容库，避免首次打开文件选择器传入空路径报错。
gcc -shared -fPIC -O2 -Wall -Wextra -Werror \
  "$APP_SCRIPT_DIR/patches/jriver-filechooser-empty-path.c" \
  -o "$APPDIR/usr/lib/jriver-filechooser-empty-path.so" -ldl -pthread
if ! nm -D --defined-only -P "$APPDIR/usr/lib/jriver-filechooser-empty-path.so" \
     | awk '$2 == "T" { sub(/@.*/, "", $1); print $1 }' \
     | grep -qxF 'gtk_file_chooser_set_current_folder'; then
  echo "错误：jriver-filechooser-empty-path.so 未导出 gtk_file_chooser_set_current_folder。" >&2
  exit 1
fi

# 为 JRWeb 建立包装脚本：仅对该子进程及其派生的 JRWebChromium 补充私有 cef-runtime 与 WebKitGTK 路径。
if [[ -x "$JRIVER_DIR/JRWeb" && ! -e "$JRIVER_DIR/JRWeb.real" ]]; then
  mv -- "$JRIVER_DIR/JRWeb" "$JRIVER_DIR/JRWeb.real"
  cat > "$JRIVER_DIR/JRWeb" <<'EOF_JRWEB'
#!/bin/sh
set -e

SELF="$(readlink -f "$0")"
SELF_DIR="$(dirname "$SELF")"
APPDIR="${APPDIR:-$(cd "$SELF_DIR/../../../.." && pwd)}"
JRIVER_DIR="$APPDIR/usr/lib/jriver/Media Center __MC_VER__"

export APPDIR
export LD_LIBRARY_PATH="$JRIVER_DIR/cef-runtime:$JRIVER_DIR:$APPDIR/usr/lib/x86_64-linux-gnu:$APPDIR/usr/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export WEBKIT_EXEC_PATH="$APPDIR/usr/lib/x86_64-linux-gnu/webkit2gtk-4.1"
export WEBKIT_INJECTED_BUNDLE_PATH="$APPDIR/usr/lib/x86_64-linux-gnu/webkit2gtk-4.1/injected-bundle"
export JRIVER_CEF_SKIP_SHUTDOWN=1
export PATH_MAPPING="${PATH_MAPPING:-/usr/lib/jriver/Media Center __MC_VER__:$JRIVER_DIR,/usr/lib/jriver/MC__MC_VER__:$APPDIR/usr/lib/jriver/MC__MC_VER__,/usr/share/alsa:$APPDIR/usr/share/alsa,/etc/alsa:$APPDIR/etc/alsa}"
export PATHMAP_RELSYMLINK=1
export PATHMAP_REVERSE=0
case ":${LD_PRELOAD:-}:" in
  *":$APPDIR/usr/lib/jriver-cef-shutdown-guard.so:"*) ;;
  *) export LD_PRELOAD="$APPDIR/usr/lib/jriver-cef-shutdown-guard.so${LD_PRELOAD:+:$LD_PRELOAD}" ;;
esac
case ":${LD_PRELOAD:-}:" in
  *":$APPDIR/usr/lib/path-mapping.so:"*) ;;
  *) export LD_PRELOAD="${LD_PRELOAD:+$LD_PRELOAD:}$APPDIR/usr/lib/path-mapping.so" ;;
esac

exec "$JRIVER_DIR/JRWeb.real" "$@"
EOF_JRWEB
  sed -i "s|__MC_VER__|${MC_VER}|g" "$JRIVER_DIR/JRWeb"
  chmod 0755 "$JRIVER_DIR/JRWeb"
fi

# 补齐 Ubuntu 24.04 的 WebKitGTK 4.1 子进程目录，供 JRWeb 使用。
WEBKIT_SOURCE_DIR="/usr/lib/$MULTIARCH/webkit2gtk-4.1"
[[ -d "$WEBKIT_SOURCE_DIR" ]] || {
  echo "错误：构建环境中缺少 WebKitGTK 4.1 目录：$WEBKIT_SOURCE_DIR" >&2
  exit 1
}
mkdir -p "$APPDIR/usr/lib/$MULTIARCH"
rm -rf -- "$APPDIR/usr/lib/$MULTIARCH/webkit2gtk-4.1"
cp -a "$WEBKIT_SOURCE_DIR" "$APPDIR/usr/lib/$MULTIARCH/"

# 补齐 ALSA PulseAudio 插件、ALSA 配置与 PulseAudio 私有库，解决无声和蓝牙音频输出。
ALSA_PLUGIN_SRC="/usr/lib/$MULTIARCH/alsa-lib"
[[ -f "$ALSA_PLUGIN_SRC/libasound_module_pcm_pulse.so" ]] || {
  echo "错误：构建环境中缺少 ALSA PulseAudio 插件：$ALSA_PLUGIN_SRC/libasound_module_pcm_pulse.so" >&2
  exit 1
}
rm -rf -- "$APPDIR/usr/lib/alsa-lib" "$APPDIR/usr/share/alsa" "$APPDIR/etc/alsa"
mkdir -p "$APPDIR/usr/lib" "$APPDIR/usr/share" "$APPDIR/etc/alsa/conf.d"
cp -a "$ALSA_PLUGIN_SRC" "$APPDIR/usr/lib/alsa-lib"
cp -a /usr/share/alsa "$APPDIR/usr/share/alsa"
if [[ -d /etc/alsa/conf.d ]]; then
  cp -aL /etc/alsa/conf.d/. "$APPDIR/etc/alsa/conf.d/"
fi
if [[ ! -f "$APPDIR/etc/alsa/conf.d/50-pulseaudio.conf" && -f "/usr/share/alsa/alsa.conf.d/50-pulseaudio.conf" ]]; then
  cp -aL "/usr/share/alsa/alsa.conf.d/50-pulseaudio.conf" "$APPDIR/etc/alsa/conf.d/50-pulseaudio.conf"
fi
if [[ ! -f "$APPDIR/etc/alsa/conf.d/99-pulseaudio-default.conf" ]]; then
  for pulse_default_src in \
    /etc/alsa/conf.d/99-pulseaudio-default.conf.example \
    /usr/share/alsa/alsa.conf.d/99-pulseaudio-default.conf \
    /usr/share/alsa/alsa.conf.d/99-pulseaudio-default.conf.example; do
    if [[ -f "$pulse_default_src" ]]; then
      cp -aL "$pulse_default_src" "$APPDIR/etc/alsa/conf.d/99-pulseaudio-default.conf"
      break
    fi
  done
fi
rm -f -- "$APPDIR/etc/alsa/conf.d/99-pulseaudio-default.conf.example"

PULSE_COMMON="$(find "/usr/lib/$MULTIARCH/pulseaudio" -maxdepth 1 -type f -name 'libpulsecommon-*.so' -print -quit)"
[[ -n "$PULSE_COMMON" ]] || {
  echo "错误：构建环境中缺少 libpulsecommon 共享库。" >&2
  exit 1
}

# 补齐 GTK3 Fcitx5 与 IBus 输入法模块。
GTK_IMMODULE_DIR="$APPDIR/usr/lib/gtk-3.0/3.0.0/immodules"
mkdir -p "$GTK_IMMODULE_DIR"
FCITX_MODULE="$(find /usr/lib -type f -path '*/gtk-3.0/*/immodules/im-fcitx5.so' -print -quit)"
IBUS_MODULE="$(find /usr/lib -type f -path '*/gtk-3.0/*/immodules/im-ibus.so' -print -quit)"
[[ -n "$FCITX_MODULE" ]] || {
  echo "错误：构建环境中缺少 GTK3 Fcitx5 输入模块。" >&2
  exit 1
}
cp -aL "$FCITX_MODULE" "$GTK_IMMODULE_DIR/im-fcitx5.so"
if [[ -n "$IBUS_MODULE" ]]; then
  cp -aL "$IBUS_MODULE" "$GTK_IMMODULE_DIR/im-ibus.so"
fi

# 复用官方桌面入口并修正图标名，将官方 200x200 Logo.png 转为 256x256 标准 PNG 供 linuxdeploy 部署。
DESKTOP_FILE="$APPDIR/usr/share/applications/media_center_${MC_VER}.desktop"
ICON_FILE="$APPDIR/usr/share/icons/hicolor/256x256/apps/mediacenter.png"
[[ -f "$DESKTOP_FILE" ]] || {
  echo "错误：缺少官方桌面入口：$DESKTOP_FILE" >&2
  exit 1
}
sed -i -e 's|^Icon=.*$|Icon=mediacenter|' "$DESKTOP_FILE"
grep -q '^StartupWMClass=' "$DESKTOP_FILE" || printf 'StartupWMClass=Media_Center_%s\n' "$MC_VER" >> "$DESKTOP_FILE"

LOGO_SRC="$JRIVER_DIR/Data/Default Art/Logo.png"
[[ -f "$LOGO_SRC" ]] || {
  echo "错误：缺少官方图标文件：$LOGO_SRC" >&2
  exit 1
}
mkdir -p "$(dirname "$ICON_FILE")"
convert "$LOGO_SRC" -resize 256x256 "$ICON_FILE"
