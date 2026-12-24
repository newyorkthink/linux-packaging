#!/usr/bin/env bash
set -Eeuo pipefail

# 调用方指定版本字段、带版本号的校验清单地址和清单内的相对路径。
TOKEN='{version}'
if (( $# != 5 )) || [[ -z "$1" || -z "$2" || "$3" != https://*"$TOKEN"* || "$4" != *"$TOKEN"* || -z "$5" ]]; then
  echo "用法：$0 <版本 JSON URL> <版本字段> <含 {version} 的 SHA-256 清单 URL> <含 {version} 的资产相对路径> <输出文件>" >&2
  exit 2
fi

# 通过同一个公共下载器获取元数据和最终资产。
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DOWNLOAD_FILE="$SCRIPT_DIR/download_file.sh"
METADATA="$(mktemp)"
trap 'rm -f -- "$METADATA"' EXIT

# 只接受指定字段给出的点分数字版本，防止预发布标记或路径混入地址。
"$DOWNLOAD_FILE" "$1" "$METADATA"
VERSION="$(jq -er --arg field "$2" '.[$field] | strings' "$METADATA")"
if [[ ! "$VERSION" =~ ^[0-9]+([.][0-9]+)+$ ]]; then
  echo "错误：JSON 字段 $2 没有提供有效的正式版本号。" >&2
  exit 1
fi

# 清单和资产使用同一版本，只允许清单所在目录下的相对路径。
CHECKSUM_URL="${3//"$TOKEN"/$VERSION}"
ASSET_PATH="${4//"$TOKEN"/$VERSION}"
if [[ ! "$ASSET_PATH" =~ ^[[:alnum:]_+-][[:alnum:]_./+-]*$ || "$ASSET_PATH" == *..* ]]; then
  echo "错误：资产相对路径无效：$ASSET_PATH" >&2
  exit 1
fi

# 精确匹配完整路径，缺失、重复或格式错误的摘要均不能用于下载。
"$DOWNLOAD_FILE" "$CHECKSUM_URL" "$METADATA"
SHA256="$(awk -v path="$ASSET_PATH" 'NF == 2 && ($2 == path || $2 == "*" path) {print $1}' "$METADATA")"
if [[ ! "$SHA256" =~ ^[[:xdigit:]]{64}$ ]]; then
  echo "错误：校验清单未提供唯一有效的 SHA-256：$ASSET_PATH" >&2
  exit 1
fi

# 校验通过后才向标准输出返回本次下载的版本。
"$DOWNLOAD_FILE" "${CHECKSUM_URL%/*}/$ASSET_PATH" "$5" "$SHA256" >&2
printf '%s\n' "$VERSION"
