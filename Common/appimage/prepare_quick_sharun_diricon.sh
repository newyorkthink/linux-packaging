#!/usr/bin/env bash
# 为 quick-sharun 封装前按需压缩超大 .DirIcon，满足 131072 字节 SquashFS 元数据 sidecar 槽位上限。
# 仅替换 AppDir/.DirIcon，保留 AppDir 内原图标文件及 <= 96 KiB 的 .DirIcon；所需 ImageMagick 由调用方按需准备。
set -Eeuo pipefail

MAX_BYTES=98304

die() {
  echo "错误：$*" >&2
  exit 1
}

if [[ $# -ne 1 ]]; then
  die "用法：$0 <AppDir>"
fi

input="$1"
if [[ -z "$input" || "$input" == "/" ]]; then
  die "拒绝空路径或根目录。"
fi
if [[ ! -d "$input" ]]; then
  die "不是有效目录：$input"
fi

APPDIR="$(cd -- "$input" && pwd -P)"
if [[ -z "$APPDIR" || "$APPDIR" == "/" ]]; then
  die "拒绝空路径或根目录。"
fi

diricon="$APPDIR/.DirIcon"
if [[ ! -e "$diricon" || -d "$diricon" ]]; then
  exit 0
fi

orig_size="$(stat -Lc '%s' -- "$diricon")"
if (( orig_size <= MAX_BYTES )); then
  exit 0
fi

CONVERTER=""
if command -v magick >/dev/null 2>&1; then
  CONVERTER="magick"
elif command -v convert >/dev/null 2>&1; then
  CONVERTER="convert"
else
  die "缺少 ImageMagick（magick 或 convert），无法压缩超大 .DirIcon：$diricon（${orig_size} 字节）。"
fi

tmp="$(mktemp "$APPDIR/.DirIcon.tmp.XXXXXXXX")"
trap 'rm -f -- "$tmp"' EXIT

try_compress() {
  local resize_arg="$1"
  local format_spec="$2"
  shift 2

  "$CONVERTER" -background none "$diricon" -resize "$resize_arg" -strip "$@" "${format_spec}:$tmp" || return 1
  local magic out_size
  magic="$(head -c 4 -- "$tmp" || true)"
  if [[ ! -s "$tmp" || "$magic" != $'\x89PNG' ]]; then
    return 1
  fi
  out_size="$(stat -c '%s' -- "$tmp")"
  if (( out_size <= MAX_BYTES )); then
    mv -fT -- "$tmp" "$diricon"
    chmod 0644 -- "$diricon"
    echo "已压缩超大 .DirIcon：$diricon（${orig_size} -> ${out_size} 字节，${format_spec} ${resize_arg}）"
    return 0
  fi
  return 1
}

# 优先尝试保留真彩色 PNG32；若仍超过 96 KiB，再逐级降为索引 PNG8 与更小尺寸。
if try_compress '256x256>' PNG32; then
  exit 0
fi
if try_compress '256x256>' PNG8 -colors 256; then
  exit 0
fi
if try_compress '192x192>' PNG8 -colors 256; then
  exit 0
fi
if try_compress '128x128>' PNG8 -colors 256; then
  exit 0
fi

die "压缩后 .DirIcon 仍超过 ${MAX_BYTES} 字节上限：$diricon（原大小 ${orig_size} 字节）。"
