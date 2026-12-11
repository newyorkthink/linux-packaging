#!/usr/bin/env bash
set -Eeuo pipefail

# 包名只接受 PEP 508 规范的 PyPI 发行包名，安装目录由调用方显式指定。
if (( $# < 2 || $# > 3 )) || [[ ! "$1" =~ ^[A-Za-z0-9]([A-Za-z0-9._-]*[A-Za-z0-9])?$ ]] || [[ -z "$2" || "$2" == -* || "$2" == "/" ]]; then
  echo "用法：$0 <PyPI 包名> <安装目录> [Python 解释器]" >&2
  exit 2
fi

PACKAGE_NAME="$1"
TARGET_DIR="$2"
PYTHON_BIN="${3:-python3}"

if [[ "$PYTHON_BIN" == -* ]]; then
  echo "错误：无效的 Python 解释器：$PYTHON_BIN" >&2
  exit 2
fi

# 要求安装目录为空或尚不存在，避免旧版本元数据残留，不自动删除已有文件。
if [[ -L "$TARGET_DIR" || ( -e "$TARGET_DIR" && ! -d "$TARGET_DIR" ) ]]; then
  echo "错误：安装目录已存在且不是目录：$TARGET_DIR" >&2
  exit 1
fi
if [[ -d "$TARGET_DIR" ]]; then
  shopt -s nullglob dotglob
  EXISTING_ENTRIES=("$TARGET_DIR"/*)
  shopt -u nullglob dotglob
  if (( ${#EXISTING_ENTRIES[@]} > 0 )); then
    echo "错误：安装目录必须为空或尚不存在：$TARGET_DIR" >&2
    exit 1
  fi
fi

# Python 和 pip 所需的系统依赖由构建环境提前准备。
if ! command -v "$PYTHON_BIN" >/dev/null 2>&1; then
  echo "错误：构建环境未找到 Python 解释器：$PYTHON_BIN" >&2
  exit 1
fi
if ! "$PYTHON_BIN" -m pip --version >/dev/null 2>&1; then
  echo "错误：构建环境未安装 pip：$PYTHON_BIN" >&2
  exit 1
fi

mkdir -p -- "$TARGET_DIR"

# 使用 --target 将主包及其全部依赖完整写入目标目录，避免依赖宿主 site-packages。
"$PYTHON_BIN" -m pip install   --no-input   --disable-pip-version-check   --no-cache-dir   --target "$TARGET_DIR"   "$PACKAGE_NAME" >&2

# 仅从本次安装的目标目录读取已安装包版本，stdout 只返回非空版本号。
VERSION="$("$PYTHON_BIN" - "$TARGET_DIR" "$PACKAGE_NAME" <<'PY'
import importlib.metadata
import re
import sys


def normalize(name: str) -> str:
    return re.sub(r"[-_.]+", "-", name).lower()


target_dir, package_name = sys.argv[1], sys.argv[2]
expected = normalize(package_name)
matches = [
    dist.version
    for dist in importlib.metadata.distributions(path=[target_dir])
    if dist.metadata and normalize(dist.metadata.get("Name", "")) == expected
]
if len(matches) != 1 or not matches[0]:
    raise SystemExit(f"错误：未在目标目录找到唯一的已安装包版本：{package_name}")
print(matches[0])
PY
)"

[[ -n "$VERSION" && "$VERSION" != *[[:space:]]* ]] || {
  echo "错误：读取到的 PyPI 包版本无效：$PACKAGE_NAME" >&2
  exit 1
}

printf '%s\n' "$VERSION"
