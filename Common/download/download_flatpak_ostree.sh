#!/usr/bin/env bash

# 命令失败、引用未定义变量或管道执行失败时退出。
set -Eeuo pipefail

# 定位公共下载入口，不依赖调用者当前目录。
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

# 本入口只从官方 HTTPS .flatpakrepo 验签拉取并检出指定 Flatpak ref，不安装应用或拉取 runtime。
if (( $# != 5 )); then
  echo "用法：$0 <HTTPS .flatpakrepo URL> <Flatpak 应用 ID> <架构> <分支> <检出输出目录>" >&2
  exit 2
fi

REPO_FILE_URL="$1"
APP_ID="$2"
FLATPAK_ARCH="$3"
FLATPAK_BRANCH="$4"
OUTPUT_DIR="$5"

[[ -n "$REPO_FILE_URL" && -n "$APP_ID" && -n "$FLATPAK_ARCH" && -n "$FLATPAK_BRANCH" && -n "$OUTPUT_DIR" ]] || {
  echo "错误：所有参数均不能为空。" >&2
  exit 2
}

[[ "$OUTPUT_DIR" != "/" ]] || {
  echo "错误：禁止将 Flatpak 检出到根目录。" >&2
  exit 2
}

for cmd in ostree python3; do
  command -v "$cmd" >/dev/null 2>&1 || {
    echo "错误：Flatpak OSTree 拉取需要 ${cmd}。" >&2
    exit 1
  }
done

[[ ! -e "$OUTPUT_DIR" && ! -L "$OUTPUT_DIR" ]] || {
  echo "错误：检出输出目录已存在：$OUTPUT_DIR" >&2
  exit 2
}

mkdir -p "$(dirname -- "$OUTPUT_DIR")"
WORK_TMP="$(mktemp -d -p "$(dirname -- "$OUTPUT_DIR")" ".flatpak-ostree-XXXXXX")"
trap 'rm -rf -- "$WORK_TMP"' EXIT

# 复用公共下载入口下载 .flatpakrepo 文件。
"$SCRIPT_DIR/download_file.sh" "$REPO_FILE_URL" "$WORK_TMP/app.flatpakrepo"

# 解析并校验 [Flatpak Repo] 中的 HTTPS 仓库地址与 Base64 GPG 公钥。
REPO_URL="$(
  python3 - "$WORK_TMP/app.flatpakrepo" "$WORK_TMP/repo.gpg" << 'PY'
import base64
import binascii
from pathlib import Path
import sys
from urllib.parse import urlsplit

repo_file = Path(sys.argv[1])
gpg_out = Path(sys.argv[2])

in_section = False
url_val = ""
gpg_val = ""
for raw_line in repo_file.read_text(encoding="utf-8").splitlines():
    line = raw_line.strip()
    if not line or line.startswith("#"):
        continue
    if line.startswith("["):
        in_section = (line == "[Flatpak Repo]")
        continue
    if not in_section:
        continue
    if line.startswith("Url="):
        url_val = line.split("=", 1)[1].strip()
    elif line.startswith("GPGKey="):
        gpg_val = line.split("=", 1)[1].strip()

if not url_val or not gpg_val:
    raise SystemExit("错误：.flatpakrepo 缺少 [Flatpak Repo] 的 Url 或 GPGKey 字段。")

parsed = urlsplit(url_val)
if (
    parsed.scheme != "https"
    or not parsed.hostname
    or parsed.username is not None
    or parsed.password is not None
    or parsed.fragment
    or any(ch.isspace() or ord(ch) < 32 for ch in url_val)
    or "\x7f" in url_val
):
    raise SystemExit(f"错误：.flatpakrepo 中的 Url 不是合法 HTTPS 地址：{url_val!r}")

try:
    gpg_bytes = base64.b64decode(gpg_val, validate=True)
except (binascii.Error, ValueError) as exc:
    raise SystemExit(f"错误：.flatpakrepo 中的 GPGKey Base64 解码失败：{exc}") from exc

if not gpg_bytes:
    raise SystemExit("错误：.flatpakrepo 中的 GPGKey 为空。")

gpg_out.write_bytes(gpg_bytes)
print(url_val)
PY
)"

OSTREE_REF="app/${APP_ID}/${FLATPAK_ARCH}/${FLATPAK_BRANCH}"

# 使用隔离临时仓库初始化 OSTree，强制开启 GPG 验签后拉取并检出目标 ref。
mkdir -p "$WORK_TMP/repo"
ostree --repo="$WORK_TMP/repo" init --mode=bare-user
ostree --repo="$WORK_TMP/repo" remote add \
  --set=gpg-verify=true \
  --gpg-import="$WORK_TMP/repo.gpg" \
  upstream "$REPO_URL"
ostree --repo="$WORK_TMP/repo" pull --depth=0 upstream "$OSTREE_REF"
ostree --repo="$WORK_TMP/repo" checkout --user-mode "$OSTREE_REF" "$WORK_TMP/checkout"

[[ -d "$WORK_TMP/checkout/files" ]] || {
  echo "错误：检出目录缺少 files 子目录：${OSTREE_REF}" >&2
  exit 1
}

# 全部校验与检出成功后移动目录，不覆盖已有路径。
mv -T -n -- "$WORK_TMP/checkout" "$OUTPUT_DIR"
[[ ! -e "$WORK_TMP/checkout" ]] || {
  echo "错误：检出输出目录已存在：$OUTPUT_DIR" >&2
  exit 1
}
