#!/usr/bin/env bash

# 启用严格模式，在命令执行失败、引用未定义变量或管道执行失败时退出。
set -Eeuo pipefail

if [[ $# -ne 2 || -z "${1:-}" || ! -d "$1" || ! "${2:-}" =~ ^[0-9]+$ ]]; then
  echo "用法：$0 <AppDir> <MC 主版本>" >&2
  exit 2
fi

APPDIR="$(cd -- "$1" && pwd -P)"
MC_VER="$2"
JRIVER_DIR="$APPDIR/usr/lib/jriver/Media Center ${MC_VER}"

[[ "$APPDIR" != / && -d "$JRIVER_DIR" ]] || {
  echo "错误：无效的 AppDir 或 JRiver 程序目录：$APPDIR" >&2
  exit 2
}

# 清理 linuxdeploy 重复复制到 usr/lib 的 JRiver 与 CEF 私有库，避免体积重复及 CEF 的 libEGL.so 干扰主程序图形栈。
shopt -s nullglob
for private_lib in \
  "$JRIVER_DIR"/*.so* \
  "$JRIVER_DIR"/Plugins/*.so* \
  "$JRIVER_DIR"/cef-runtime/*.so*; do
  rm -f -- "$APPDIR/usr/lib/$(basename "$private_lib")"
done
shopt -u nullglob

# 最终封装前核验核心运行文件齐全。
for required_file in \
  "$APPDIR/usr/bin/mediacenter${MC_VER}" \
  "$APPDIR/usr/lib/path-mapping.so" \
  "$APPDIR/usr/lib/alsa-lib/libasound_module_pcm_pulse.so" \
  "$APPDIR/usr/share/alsa/alsa.conf" \
  "$APPDIR/etc/alsa/conf.d/50-pulseaudio.conf" \
  "$APPDIR/etc/alsa/conf.d/99-pulseaudio-default.conf" \
  "$APPDIR/usr/lib/libpulse.so.0" \
  "$APPDIR/usr/lib/jriver-cef-shutdown-guard.so" \
  "$APPDIR/usr/lib/jriver-filechooser-empty-path.so" \
  "$APPDIR/usr/lib/gtk-3.0/3.0.0/immodules/im-fcitx5.so" \
  "$JRIVER_DIR/JRWeb" \
  "$JRIVER_DIR/JRWeb.real" \
  "$JRIVER_DIR/cef-runtime/libcef.so" \
  "$JRIVER_DIR/cef-runtime/icudtl.dat"; do
  if [[ ! -s "$required_file" ]]; then
    echo "错误：最终 AppDir 缺少关键运行文件：$required_file" >&2
    exit 1
  fi
done

if ! find "$APPDIR/usr/lib" -maxdepth 2 -type f -name 'libpulsecommon-*.so' -print -quit | grep -q .; then
  echo "错误：最终 AppDir 缺少 libpulsecommon 共享库。" >&2
  exit 1
fi
