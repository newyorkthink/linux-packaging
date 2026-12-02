#!/usr/bin/env bash

set -Eeuo pipefail

usage() {
  cat <<'USAGE'
用法：
  # 只读预览将要删除的 Release 信息与附件清单（不执行删除）
  bash Scripts/release/delete_release.sh --repo "<所有者>/<仓库>" --tag "<Release 标签>" --preview

  # 删除指定标签的整个 Release（保留对应的 Git Tag）
  bash Scripts/release/delete_release.sh --repo "<所有者>/<仓库>" --tag "<Release 标签>" --yes

  # 删除指定标签的整个 Release，并同步删除远端对应的 Git Tag
  bash Scripts/release/delete_release.sh --repo "<所有者>/<仓库>" --tag "<Release 标签>" --delete-tag --yes

参数：
  --repo        GitHub.com 仓库，格式为 OWNER/REPO。
  --tag         已核实的 Release 标签，必须明确填写。
  --delete-tag  可选；在确认 Release 删除后，一并删除远端对应的 Git Tag。
  --preview     只读预览目标 Release、附件列表与 Tag 状态；与 --yes 互斥。
  --yes         确认执行删除；与 --preview 互斥，两者必须二选一。
  --help        显示说明。

依赖：Bash、gh、jq；使用运行环境已有认证（支持 GH_TOKEN）及目标仓库的发布写权限。
目标已不存在且完整查询成功时返回 0；参数错误返回 2；其他失败返回非零。
USAGE
}

die() {
  printf '错误：%s\n' "$*" >&2
  exit 1
}

usage_error() {
  printf '参数错误：%s；使用 --help 查看用法。\n' "$*" >&2
  exit 2
}

# 解析并检查全部参数，确认或预览前不访问 GitHub。
repository=
release_tag=
delete_tag=false
preview_only=false
confirmed=false
while (( $# > 0 )); do
  case "$1" in
    --repo|--tag)
      (( $# >= 2 )) || usage_error "$1 缺少值"
      [[ -n "$2" && "$2" != -* && ! "$2" =~ [[:cntrl:]] ]] || usage_error "$1 的值为空、以短横线开头或含控制字符"
      case "$1" in
        --repo)
          [[ -z "$repository" ]] || usage_error "--repo 重复"
          repository=$2
          ;;
        --tag)
          [[ -z "$release_tag" ]] || usage_error "--tag 重复"
          release_tag=$2
          ;;
      esac
      shift 2
      ;;
    --delete-tag)
      [[ "$delete_tag" == false ]] || usage_error "--delete-tag 重复"
      delete_tag=true
      shift
      ;;
    --preview)
      [[ "$preview_only" == false ]] || usage_error "--preview 重复"
      preview_only=true
      shift
      ;;
    --yes)
      [[ "$confirmed" == false ]] || usage_error "--yes 重复"
      confirmed=true
      shift
      ;;
    --help|-h)
      usage
      exit 0
      ;;
    *)
      usage_error "未知参数：$1"
      ;;
  esac
done

[[ -n "$repository" && -n "$release_tag" ]] || usage_error "--repo 与 --tag 必须全部填写"
[[ "$repository" =~ ^[A-Za-z0-9-]+/[A-Za-z0-9_.-]+$ && "$repository" != */. && "$repository" != */.. ]] || usage_error "--repo 必须为 OWNER/REPO"
if [[ "$preview_only" == true && "$confirmed" == true ]]; then
  usage_error "--preview 与 --yes 不能同时使用"
fi
if [[ "$preview_only" == false && "$confirmed" == false ]]; then
  usage_error "必须提供 --preview（只读预览）或 --yes（确认删除）"
fi

# 只检查已有依赖和认证，不安装软件，也不输出账户或凭据。
command -v gh >/dev/null 2>&1 || die "缺少 gh，请先安装 GitHub CLI"
command -v jq >/dev/null 2>&1 || die "缺少 jq，请先安装 jq"
if ! gh auth status --hostname github.com >/dev/null 2>&1; then
  die "gh 认证不可用，请检查运行环境的 github.com 认证"
fi

# 分别对 Release 标签路径段和 Git 引用路径段做 URL 编码，兼容含特殊字符或斜杠的标签名。
encoded_tag="$(jq -rn --arg tag "$release_tag" '$tag | @uri')"
encoded_ref_tag="$(jq -rn --arg tag "$release_tag" '$tag | split("/") | map(@uri) | join("/")')"

# 查询指定标签的 Release；找到时写入 LAST_RELEASE_JSON 并返回 0，确认为 404 时返回 3，其他错误直接终止。
LAST_RELEASE_JSON=
fetch_release_by_tag() {
  local response status
  LAST_RELEASE_JSON=
  if response="$(gh api --hostname github.com "repos/$repository/releases/tags/$encoded_tag" 2>&1)"; then
    jq -e --arg tag "$release_tag" '
      type == "object" and .tag_name == $tag
      and (.id | type) == "number" and .id > 0 and .id == (.id | floor)
    ' <<< "$response" >/dev/null || die "Release 响应无效或标签不匹配"
    LAST_RELEASE_JSON=$response
    return 0
  else
    status=$?
    if [[ "$response" == *"(HTTP 404)"* ]]; then
      return 3
    fi
    printf '%s\n' "$response" >&2
    exit "$status"
  fi
}

# 按 Release 编号查询对象是否存在；存在返回 0，确认为 404 返回 3，其他错误直接终止。
check_release_id_exists() {
  local response status
  if response="$(gh api --hostname github.com "repos/$repository/releases/$1" 2>&1)"; then
    return 0
  else
    status=$?
    if [[ "$response" == *"(HTTP 404)"* ]]; then
      return 3
    fi
    printf '%s\n' "$response" >&2
    exit "$status"
  fi
}

# 完整读取指定 Release 的全部附件分页，并校验每页元数据。
read_assets() {
  gh api --hostname github.com --paginate "repos/$repository/releases/$1/assets?per_page=100" |
    jq -se '
      if length > 0 and all(.[]; type == "array")
      then add
      else error("附件分页响应无效")
      end |
      if all(.[];
        type == "object" and (.name | type) == "string"
        and (.id | type) == "number" and .id > 0 and .id == (.id | floor))
      then .
      else error("附件元数据无效")
      end'
}

# 查询远端 Git Tag 是否存在；存在返回 0，确认为 404 或仅前缀匹配到其他标签时返回 3，其他错误直接终止。
check_remote_tag_exists() {
  local response status match_state
  if response="$(gh api --hostname github.com "repos/$repository/git/ref/tags/$encoded_ref_tag" 2>&1)"; then
    match_state="$(
      jq -r --arg ref "refs/tags/$release_tag" '
        if type == "object" and (.ref | type) == "string" then
          if .ref == $ref then "found" else "invalid" end
        elif type == "array" and all(.[]; type == "object" and (.ref | type) == "string") then
          if any(.[]; .ref == $ref) then "found" else "missing" end
        else
          "invalid"
        end
      ' <<< "$response"
    )"
    case "$match_state" in
      found) return 0 ;;
      missing) return 3 ;;
      *) die "远端 Tag 响应无效或引用名不匹配" ;;
    esac
  else
    status=$?
    if [[ "$response" == *"(HTTP 404)"* ]]; then
      return 3
    fi
    printf '%s\n' "$response" >&2
    exit "$status"
  fi
}

# 查询当前 Release 与远端 Tag 状态。
release_exists=false
release_id=
release_title=
release_draft=
release_prerelease=
assets_json='[]'
asset_count=0

if fetch_release_by_tag; then
  release_exists=true
  release_id="$(jq -r '.id' <<< "$LAST_RELEASE_JSON")"
  release_title="$(jq -r '.name // ""' <<< "$LAST_RELEASE_JSON")"
  release_draft="$(jq -r '.draft' <<< "$LAST_RELEASE_JSON")"
  release_prerelease="$(jq -r '.prerelease' <<< "$LAST_RELEASE_JSON")"
  assets_json="$(read_assets "$release_id")"
  asset_count="$(jq -r 'length' <<< "$assets_json")"
else
  fetch_status=$?
  (( fetch_status == 3 )) || exit "$fetch_status"
fi

tag_exists=false
if [[ "$preview_only" == true || "$delete_tag" == true ]]; then
  if check_remote_tag_exists; then
    tag_exists=true
  else
    tag_status=$?
    (( tag_status == 3 )) || exit "$tag_status"
  fi
fi

# 仅预览模式：输出完整目标详情后退出，不执行任何写入或删除。
if [[ "$preview_only" == true ]]; then
  printf '仓库：%s\n' "$repository"
  printf '标签：%s\n' "$release_tag"
  if [[ "$release_exists" == true ]]; then
    printf 'Release 状态：存在（ID=%s，标题=%s，draft=%s，prerelease=%s）\n' \
      "$release_id" "${release_title:-<无标题>}" "$release_draft" "$release_prerelease"
    printf '包含附件数量：%s\n' "$asset_count"
    if (( asset_count > 0 )); then
      printf '包含附件清单：\n'
      jq -r '.[] | "  - " + .name' <<< "$assets_json"
    fi
  else
    printf 'Release 状态：不存在\n'
  fi
  if [[ "$tag_exists" == true ]]; then
    printf '远端 Git Tag：存在（refs/tags/%s）\n' "$release_tag"
  else
    printf '远端 Git Tag：不存在\n'
  fi
  if [[ "$delete_tag" == true ]]; then
    printf '计划操作：删除 Release 并一并删除远端 Git Tag（当前为只读预览，未执行删除）\n'
  else
    printf '计划操作：仅删除 Release，保留远端 Git Tag（当前为只读预览，未执行删除）\n'
  fi
  exit 0
fi

# 执行 Release 删除并在删除后二次复查确认。
deleted_release=false
if [[ "$release_exists" == true ]]; then
  # 删除前再次核对标签指向的 Release 编号，防止查询期间被并发替换。
  if fetch_release_by_tag; then
    current_release_id="$(jq -r '.id' <<< "$LAST_RELEASE_JSON")"
    [[ "$current_release_id" == "$release_id" ]] || die "查询期间 Release 已变化，停止删除"
  else
    recheck_status=$?
    (( recheck_status == 3 )) || exit "$recheck_status"
    release_exists=false
  fi
fi

if [[ "$release_exists" == true ]]; then
  if delete_output="$(
    gh api --hostname github.com --method DELETE "repos/$repository/releases/$release_id" 2>&1
  )"; then
    :
  else
    delete_status=$?
    if [[ "$delete_output" != *"(HTTP 404)"* ]]; then
      printf '%s\n' "$delete_output" >&2
      exit "$delete_status"
    fi
    printf '删除期间 Release 已不存在，重新查询确认。\n'
  fi

  # 复查原 Release 编号与标签接口，确认目标 Release 已彻底移除。
  if check_release_id_exists "$release_id"; then
    die "删除后复查显示 Release（ID=$release_id）仍存在，未确认删除完成"
  else
    verify_id_status=$?
    (( verify_id_status == 3 )) || exit "$verify_id_status"
  fi
  if fetch_release_by_tag; then
    die "删除后标签 $release_tag 下仍存在 Release，未确认删除完成"
  else
    verify_tag_status=$?
    (( verify_tag_status == 3 )) || exit "$verify_tag_status"
  fi
  deleted_release=true
fi

# 若显式传入 --delete-tag，再删除远端 Git Tag 并复查确认。
deleted_tag=false
if [[ "$delete_tag" == true && "$tag_exists" == true ]]; then
  if delete_tag_output="$(
    gh api --hostname github.com --method DELETE "repos/$repository/git/refs/tags/$encoded_ref_tag" 2>&1
  )"; then
    :
  else
    delete_tag_status=$?
    if [[ "$delete_tag_output" != *"(HTTP 404)"* && "$delete_tag_output" != *"Reference does not exist"* ]]; then
      printf '%s\n' "$delete_tag_output" >&2
      exit "$delete_tag_status"
    fi
    printf '删除期间远端 Tag 已不存在，重新查询确认。\n'
  fi

  if check_remote_tag_exists; then
    die "删除后复查显示远端 Tag refs/tags/$release_tag 仍存在，未确认删除完成"
  else
    verify_ref_status=$?
    (( verify_ref_status == 3 )) || exit "$verify_ref_status"
  fi
  deleted_tag=true
fi

# 按实际执行结果输出明确结论。
if [[ "$deleted_release" == true && "$deleted_tag" == true ]]; then
  printf '已删除并重新查询确认：%s 的 Release %s（原含 %s 个附件）及远端 Tag refs/tags/%s。\n' \
    "$repository" "$release_tag" "$asset_count" "$release_tag"
elif [[ "$deleted_release" == true && "$delete_tag" == true ]]; then
  printf '已删除并重新查询确认：%s 的 Release %s（原含 %s 个附件）；远端 Tag refs/tags/%s 原本不存在。\n' \
    "$repository" "$release_tag" "$asset_count" "$release_tag"
elif [[ "$deleted_release" == true ]]; then
  printf '已删除并重新查询确认：%s 的 Release %s（原含 %s 个附件）；远端 Git Tag 已按参数保留。\n' \
    "$repository" "$release_tag" "$asset_count"
elif [[ "$deleted_tag" == true ]]; then
  printf '完整查询确认 %s 不存在 Release %s；已删除并复查确认远端 Tag refs/tags/%s。\n' \
    "$repository" "$release_tag" "$release_tag"
elif [[ "$delete_tag" == true ]]; then
  printf '无需删除：完整查询确认 %s 不存在 Release %s，且不存在远端 Tag refs/tags/%s。\n' \
    "$repository" "$release_tag" "$release_tag"
else
  printf '无需删除：完整查询确认 %s 中没有标签为 %s 的 Release。\n' \
    "$repository" "$release_tag"
fi
