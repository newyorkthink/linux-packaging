#!/usr/bin/env bash

# 启用严格模式，在命令执行失败、引用未定义变量或管道执行失败时退出。
set -Eeuo pipefail

# 获取脚本所在目录的绝对路径。
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

###### 读取调用参数 ######

# 默认从 GitHub Release 下载；显式选择时改用官网校验来源或 HTTPS DEB 直链。
DOWNLOAD_SOURCE=github
RELEASE_TAG=""
BY_DEB_VERSION=false
if [[ "${1:-}" == --url ]]; then
  DOWNLOAD_SOURCE=url
  shift
elif [[ "${1:-}" == --release-tag ]]; then
  (( $# >= 3 )) || {
    echo "用法：$0 --release-tag <标签> [--by-deb-version] <owner/repo> '<固定资产名或模板/正则>' <下载 DEB 路径> <解包目录>" >&2
    exit 2
  }
  RELEASE_TAG="$2"
  DOWNLOAD_SOURCE=tagged-release
  shift 2
  if [[ "${1:-}" == --by-deb-version ]]; then
    BY_DEB_VERSION=true
    shift
  fi
elif [[ "${1:-}" == --checksum ]]; then
  DOWNLOAD_SOURCE=checksum
  shift
elif [[ "${1:-}" == --html-checksum ]]; then
  DOWNLOAD_SOURCE=html-checksum
  shift
fi

# HTML 校验来源可显式指定 JSON 中保存表格的字段，其他下载模式不受影响。
HTML_SOURCE_ARGS=()
if [[ "$DOWNLOAD_SOURCE" == html-checksum && "${1:-}" == --json-html ]]; then
  [[ -n "${2:-}" ]] || {
    echo "错误：--json-html 需要指定 HTML 字段。" >&2
    exit 1
  }
  HTML_SOURCE_ARGS=(--json-html "$2")
  shift 2
fi

# 根据下载来源检查参数数量，GitHub 和官网直链模式保留可选的包名与架构校验。
if [[ ( "$DOWNLOAD_SOURCE" == github || "$DOWNLOAD_SOURCE" == tagged-release || "$DOWNLOAD_SOURCE" == url )
      && $# -ne 4 && $# -ne 6 ]] ||
   [[ "$DOWNLOAD_SOURCE" == checksum && $# -ne 4 ]] ||
   [[ "$DOWNLOAD_SOURCE" == html-checksum && $# -ne 5 && $# -ne 7 ]]; then
  echo "用法：$0 --url <HTTPS DEB URL> <SHA-256 或空字符串> <下载 DEB 路径> <解包目录> [DEB 包名] [DEB 架构]" >&2
  echo "用法：$0 <owner/repo> '<包含 {version} 的资产名模板>' <下载 DEB 路径> <解包目录> [DEB 包名] [DEB 架构]" >&2
  echo "用法：$0 --release-tag <标签> [--by-deb-version] <owner/repo> '<固定资产名或模板/正则>' <下载 DEB 路径> <解包目录> [DEB 包名] [DEB 架构]" >&2
  echo "用法：$0 --checksum <HTTPS 校验清单 URL> '<完整资产名正则>' <下载 DEB 路径> <解包目录>" >&2
  echo "用法：$0 --html-checksum [--json-html <JSON HTML 字段>] <HTTPS 校验来源 URL> '<完整资产名的 Python 正则>' <HTTPS 资产目录 URL> <下载 DEB 路径> <解包目录> [DEB 包名] [DEB 架构]" >&2
  exit 1
fi

SOURCE_REF="$1"
ASSET_SELECTOR="$2"

# HTML 来源额外接收资产目录，移除该参数后复用原有 DEB 参数布局。
if [[ "$DOWNLOAD_SOURCE" == html-checksum ]]; then
  ASSET_BASE_URL="$3"
  set -- "$1" "$2" "${@:4}"
fi
DEB_FILE="$3"
OUTPUT_DIR="$4"
EXPECTED_DEB_PACKAGE="${5:-}"
EXPECTED_DEB_ARCHITECTURE="${6:-}"

###### 准备公共入口 ######

# 根据下载来源选用已有入口，安装和解包入口保持共用。
case "$DOWNLOAD_SOURCE" in
  url)
    DOWNLOAD_ASSET="$SCRIPT_DIR/../download/download_file.sh"
    ;;
  github)
    DOWNLOAD_ASSET="$SCRIPT_DIR/download_latest_stable_release_asset.sh"
    ;;
  tagged-release)
    if [[ "$BY_DEB_VERSION" == true ]]; then
      DOWNLOAD_ASSET="$SCRIPT_DIR/download_tagged_release_asset.sh"
    else
      DOWNLOAD_ASSET="$SCRIPT_DIR/download_latest_stable_release_asset.sh"
    fi
    ;;
  checksum)
    DOWNLOAD_ASSET="$SCRIPT_DIR/../download/download_latest_checksum_asset.sh"
    ;;
  html-checksum)
    DOWNLOAD_ASSET="$SCRIPT_DIR/../download/download_html_checksum_asset.sh"
    ;;
esac
INSTALL_PACKAGES="$SCRIPT_DIR/../apt/install_packages.sh"
EXTRACT_ARCHIVE="$SCRIPT_DIR/../archive/extract_archive.sh"

# 在下载或安装前检查本入口需要的参数，具体来源和摘要校验仍由下载入口负责。
if [[ -z "$SOURCE_REF" || ( "$DOWNLOAD_SOURCE" != url && -z "$ASSET_SELECTOR" ) || -z "$DEB_FILE" || -z "$OUTPUT_DIR" ]]; then
  echo "错误：下载来源、资产匹配规则、DEB 保存路径和解包目录不能为空。" >&2
  exit 1
fi
if [[ "$DEB_FILE" != *.deb ]]; then
  echo "错误：安装包保存路径必须以 .deb 结尾。" >&2
  exit 1
fi

# 官网直链只接收不含登录凭据的 HTTPS URL；GitHub 资源继续使用原认证入口。
if [[ "$DOWNLOAD_SOURCE" == url ]]; then
  python3 - "$SOURCE_REF" <<'PY'
import sys
from urllib.parse import urlsplit

source = urlsplit(sys.argv[1])
host = (source.hostname or "").lower()
if (
    source.scheme != "https" or not host or source.username is not None
    or source.password is not None or source.fragment
    or any(character.isspace() for character in sys.argv[1])
):
    raise SystemExit("错误：官网 DEB 地址必须是不含登录凭据或片段的 HTTPS URL。")
if host == "github.com" or host.endswith(".github.com") or host.endswith(".githubusercontent.com"):
    raise SystemExit("错误：GitHub 资源必须使用现有的认证 Release 下载入口。")
PY
  if [[ -n "$ASSET_SELECTOR" && ! "$ASSET_SELECTOR" =~ ^[[:xdigit:]]{64}$ ]]; then
    echo "错误：官网 DEB 的 SHA-256 必须为空或完整的 64 位十六进制值。" >&2
    exit 1
  fi
fi

# 统一转换为绝对路径，保证 APT 正确识别本地 DEB，并拒绝向根目录解包。
DEB_FILE="$(readlink -m -- "$DEB_FILE")"
OUTPUT_DIR="$(readlink -m -- "$OUTPUT_DIR")"
if [[ "$OUTPUT_DIR" == / ]]; then
  echo "错误：禁止把安装包解包到根目录。" >&2
  exit 1
fi

# 所需公共入口必须全部可执行，避免完成下载后才发现后续入口不可用。
for helper in "$DOWNLOAD_ASSET" "$INSTALL_PACKAGES" "$EXTRACT_ARCHIVE"; do
  if [[ ! -x "$helper" ]]; then
    echo "错误：公共入口不存在或不可执行：$helper" >&2
    exit 1
  fi
done

###### 下载、安装并解包 ######

# 下载并校验 DEB；GitHub 模式下可同时核对包名和架构。
case "$DOWNLOAD_SOURCE" in
  url)
    "$DOWNLOAD_ASSET" "$SOURCE_REF" "$DEB_FILE" "$ASSET_SELECTOR" >&2
    VERSION="$(dpkg-deb -f "$DEB_FILE" Version)"
    "$SCRIPT_DIR/../archive/check_deb_metadata.sh" \
      "$DEB_FILE" "$VERSION" "$EXPECTED_DEB_PACKAGE" "$EXPECTED_DEB_ARCHITECTURE"
    # 记录本次官方下载包的 SHA-256，版本返回仍只写入 stdout。
    sha256sum -- "$DEB_FILE" >&2
    ;;
  github)
    VERSION="$("$DOWNLOAD_ASSET" "$SOURCE_REF" "$ASSET_SELECTOR" "$DEB_FILE" "$EXPECTED_DEB_PACKAGE" "$EXPECTED_DEB_ARCHITECTURE")"
    ;;
  tagged-release)
    if [[ "$BY_DEB_VERSION" == true ]]; then
      if [[ -n "$EXPECTED_DEB_PACKAGE" ]]; then
        VERSION="$("$DOWNLOAD_ASSET" --by-deb-version "$SOURCE_REF" "$RELEASE_TAG" "$ASSET_SELECTOR" "$DEB_FILE" "$EXPECTED_DEB_PACKAGE" "$EXPECTED_DEB_ARCHITECTURE")"
      else
        VERSION="$("$DOWNLOAD_ASSET" --by-deb-version "$SOURCE_REF" "$RELEASE_TAG" "$ASSET_SELECTOR" "$DEB_FILE")"
      fi
    else
      VERSION="$("$DOWNLOAD_ASSET" --release-tag "$RELEASE_TAG" "$SOURCE_REF" "$ASSET_SELECTOR" "$DEB_FILE" "$EXPECTED_DEB_PACKAGE" "$EXPECTED_DEB_ARCHITECTURE")"
    fi
    ;;
  checksum)
    VERSION="$("$DOWNLOAD_ASSET" "$SOURCE_REF" "$ASSET_SELECTOR" "$DEB_FILE")"
    ;;
  html-checksum)
    VERSION="$("$DOWNLOAD_ASSET" "${HTML_SOURCE_ARGS[@]}" "$SOURCE_REF" "$ASSET_SELECTOR" "$ASSET_BASE_URL" "$DEB_FILE")"
    ;;
esac

# HTML 来源在系统安装前核对 DEB 实际版本，并按调用参数核对包名和架构。
if [[ "$DOWNLOAD_SOURCE" == html-checksum ]]; then
  "$SCRIPT_DIR/../archive/check_deb_metadata.sh" "$DEB_FILE" "$VERSION" "$EXPECTED_DEB_PACKAGE" "$EXPECTED_DEB_ARCHITECTURE"
fi

# 构建依赖和 APT 索引须由调用方预先准备；安装时不重复更新索引，日志统一写入 stderr。
"$INSTALL_PACKAGES" --no-update "$DEB_FILE" >&2

# 将同一份已校验并安装的 DEB 按上游原始布局解包，日志统一写入 stderr。
"$EXTRACT_ARCHIVE" "$DEB_FILE" "$OUTPUT_DIR" >&2

# 只有下载、安装和解包全部成功后，才向 stdout 返回版本号。
printf '%s\n' "$VERSION"
