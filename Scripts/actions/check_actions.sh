#!/usr/bin/env bash
# 只读查询 GitHub Actions 运行状态、Step 耗时与日志；脚本本身仓库无关，可直接复制到其他公开或私密仓库。
set -Eeuo pipefail
shopt -s inherit_errexit 2>/dev/null || true

usage() {
  cat <<'HELP'
用法：
  ./check_actions.sh [选项] [GitHub Actions URL]
  ./check_actions.sh --latest [筛选选项]
  ./check_actions.sh --run <RunID> [--failed-logs]
  ./check_actions.sh --job <JobID> [--logs]
  ./check_actions.sh --help | -h | /help

说明：
  仅执行只读 GET 查询，不触发、重跑或取消工作流，不下载构建产物，也不轮询等待。
  未显式传入 -R / --repo 或 Actions URL 时，自动解析当前目录所在 Git 仓库的 origin
  （若当前目录不在仓库中，则回退解析脚本自身所在仓库）。

目标与筛选：
  -R, --repo <所有者/仓库>   指定目标仓库（例如 owner/repo）
      --url <URL>            直接解析 GitHub Actions Run / Job / Workflow URL
      --run <RunID>          查看指定 Workflow Run 详情及 Job 汇总
      --job <JobID>          查看指定 Job 的 Step 进度与耗时
      --latest               自动展开最新一条匹配 Run 的 Job 汇总
  -n, --limit <数量>         列表模式返回的 Run 数量（1-100，默认 5）
  -w, --workflow <文件名|名> 按工作流文件名（如 build.yml）或显示名筛选
  -b, --branch <分支>        按分支名筛选
  -s, --status <状态>        按状态或结论筛选（如 failure、in_progress、success）
  -e, --event <事件>         按触发事件筛选（如 push、workflow_dispatch）

展示与日志：
      --all-jobs             展开全部成功 Job（默认成功数超过 15 项时折叠）
      --show-skipped         展开被跳过的 Job（默认只统计 skipped 总数）
      --steps                为展开的 Job 一并列出各 Step 状态与耗时
      --logs                 抓取指定 Job 或待排查 Job 的纯文本日志
      --failed-logs          抓取指定 Run 中失败/超时/取消 Job 的日志
      --tail <行数>          每个日志仅输出末尾指定行数（默认 80；0 为完整日志）
      --grep <正则>          按扩展正则筛选日志行（忽略大小写）
      --json                 输出结构化 JSON，适合程序或 AI 解析
      --color <模式>         着色模式：auto（默认，仅交互终端着色）| always | never

认证模式：
      --auto                 默认模式：已登录 gh 优先走 gh api，否则匿名查询公开仓库
      --gh                   强制使用已登录的 GitHub CLI（gh api）
      --anon                 强制匿名 REST API 查询（仅限公开仓库，不可与 --private 同用）
      --private              声明目标为私密仓库：要求已登录 gh，未登录直接拦截并提示

退出码：
  0  查询成功（即使目标 Run/Job 结论为 failure）或显示帮助
  1  网络请求失败、API 报错或缺少必要依赖
  2  命令行参数或仓库格式错误
  3  需要登录认证（例如 --private 未登录，或匿名查询遇到疑似私密仓库/限流的 401/403/404）
HELP
}

fail() {
  if declare -F error_prefix >/dev/null 2>&1; then
    printf '%s%s\n' "$(error_prefix 2)" "$*" >&2
  else
    printf '错误：%s\n' "$*" >&2
  fi
  exit 1
}

auth_fail() {
  if declare -F error_prefix >/dev/null 2>&1; then
    printf '%s%s\n' "$(error_prefix 2)" "$*" >&2
  else
    printf '需要认证：%s\n' "$*" >&2
  fi
  exit 3
}

usage_error() {
  printf '参数错误：%s；使用 --help、-h 或 /help 查看说明。\n' "$*" >&2
  exit 2
}

# 颜色控制：默认只在交互终端对状态关键字与标识着色，管道或重定向输出纯文本。
use_color_for_fd() {
  local fd="$1"
  [[ "$json_mode" == false ]] || return 1
  case "$color_mode" in
    always) return 0 ;;
    never) return 1 ;;
    auto)
      [[ -t "$fd" && -z "${NO_COLOR:-}" && "${TERM:-}" != "dumb" ]]
      ;;
  esac
}

colorize() {
  local fd="$1" code="$2" text="$3"
  if use_color_for_fd "$fd"; then
    printf '\033[%sm%s\033[0m' "$code" "$text"
  else
    printf '%s' "$text"
  fi
}

error_prefix() {
  local fd="${1:-2}"
  colorize "$fd" 31 '错误：'
}

note_prefix() {
  local fd="${1:-2}"
  colorize "$fd" 36 '说明：'
}

warn_prefix() {
  local fd="${1:-2}"
  colorize "$fd" 33 '提示：'
}

header_text() {
  local text="$1"
  colorize 1 1 "$text"
}

validate_positive_int() {
  local name="$1" value="$2" allow_zero="${3:-false}"
  if [[ "$allow_zero" == true ]]; then
    [[ "$value" =~ ^[0-9]+$ ]] || usage_error "${name} 必须为非负整数：$value"
  else
    [[ "$value" =~ ^[1-9][0-9]*$ ]] || usage_error "${name} 必须为正整数：$value"
  fi
}

parse_github_url() {
  local raw="$1" clean path
  clean="${raw%%#*}"
  clean="${clean%%\?*}"
  clean="${clean%/}"

  if [[ "$clean" =~ ^https?://github\.com/([^/]+)/([^/]+)/actions/runs/([0-9]+)/job/([0-9]+)(/.*)?$ ]]; then
    url_repo="${BASH_REMATCH[1]}/${BASH_REMATCH[2]%.git}"
    run_id="${BASH_REMATCH[3]}"
    job_id="${BASH_REMATCH[4]}"
    return 0
  fi
  if [[ "$clean" =~ ^https?://github\.com/([^/]+)/([^/]+)/actions/runs/([0-9]+)/attempts/([0-9]+)(/.*)?$ ]]; then
    url_repo="${BASH_REMATCH[1]}/${BASH_REMATCH[2]%.git}"
    run_id="${BASH_REMATCH[3]}"
    attempt_num="${BASH_REMATCH[4]}"
    return 0
  fi
  if [[ "$clean" =~ ^https?://github\.com/([^/]+)/([^/]+)/actions/runs/([0-9]+)$ ]]; then
    url_repo="${BASH_REMATCH[1]}/${BASH_REMATCH[2]%.git}"
    run_id="${BASH_REMATCH[3]}"
    return 0
  fi
  if [[ "$clean" =~ ^https?://github\.com/([^/]+)/([^/]+)/actions/workflows/([^/]+)$ ]]; then
    url_repo="${BASH_REMATCH[1]}/${BASH_REMATCH[2]%.git}"
    if [[ -z "$workflow_filter" ]]; then
      workflow_filter="${BASH_REMATCH[3]}"
    fi
    return 0
  fi
  if [[ "$clean" =~ ^https?://github\.com/([^/]+)/([^/]+)(/actions)?$ ]]; then
    path="${BASH_REMATCH[2]%.git}"
    url_repo="${BASH_REMATCH[1]}/$path"
    return 0
  fi

  usage_error "无法识别的 GitHub Actions URL：$raw"
}

parse_args() {
  repo=""
  url_arg=""
  url_repo=""
  run_id=""
  job_id=""
  attempt_num=""
  latest_mode=false
  limit=5
  workflow_filter=""
  branch_filter=""
  status_filter=""
  event_filter=""
  all_jobs=false
  show_skipped=false
  show_steps=false
  fetch_logs=false
  failed_logs=false
  tail_lines=80
  grep_pattern=""
  json_mode=false
  color_mode="auto"
  auth_mode="auto"
  assume_private=false

  while (( $# > 0 )); do
    case "$1" in
      --help|-h|/help)
        usage
        exit 0
        ;;
      -R|--repo)
        (( $# >= 2 )) || usage_error "$1 需要参数"
        repo="$2"
        shift 2
        ;;
      --url)
        (( $# >= 2 )) || usage_error '--url 需要参数'
        url_arg="$2"
        shift 2
        ;;
      --run)
        (( $# >= 2 )) || usage_error '--run 需要参数'
        run_id="$2"
        shift 2
        ;;
      --job)
        (( $# >= 2 )) || usage_error '--job 需要参数'
        job_id="$2"
        shift 2
        ;;
      --latest)
        latest_mode=true
        shift
        ;;
      -n|--limit)
        (( $# >= 2 )) || usage_error "$1 需要参数"
        limit="$2"
        shift 2
        ;;
      -w|--workflow)
        (( $# >= 2 )) || usage_error "$1 需要参数"
        workflow_filter="$2"
        shift 2
        ;;
      -b|--branch)
        (( $# >= 2 )) || usage_error "$1 需要参数"
        branch_filter="$2"
        shift 2
        ;;
      -s|--status)
        (( $# >= 2 )) || usage_error "$1 需要参数"
        status_filter="$2"
        shift 2
        ;;
      -e|--event)
        (( $# >= 2 )) || usage_error "$1 需要参数"
        event_filter="$2"
        shift 2
        ;;
      --all-jobs)
        all_jobs=true
        shift
        ;;
      --show-skipped)
        show_skipped=true
        shift
        ;;
      --steps)
        show_steps=true
        shift
        ;;
      --logs)
        fetch_logs=true
        shift
        ;;
      --failed-logs)
        failed_logs=true
        shift
        ;;
      --tail)
        (( $# >= 2 )) || usage_error '--tail 需要参数'
        tail_lines="$2"
        shift 2
        ;;
      --grep)
        (( $# >= 2 )) || usage_error '--grep 需要参数'
        grep_pattern="$2"
        shift 2
        ;;
      --json)
        json_mode=true
        shift
        ;;
      --color)
        (( $# >= 2 )) || usage_error '--color 需要参数'
        case "$2" in
          auto|always|never) color_mode="$2" ;;
          *) usage_error "--color 仅支持 auto、always 或 never：$2" ;;
        esac
        shift 2
        ;;
      --auto)
        auth_mode="auto"
        shift
        ;;
      --gh)
        auth_mode="gh"
        shift
        ;;
      --anon)
        auth_mode="anon"
        shift
        ;;
      --private)
        assume_private=true
        shift
        ;;
      --)
        shift
        (( $# == 0 )) || usage_error "不支持多余的位置参数：$1"
        ;;
      -*)
        usage_error "未知参数：$1"
        ;;
      http://*|https://*)
        [[ -z "$url_arg" ]] || usage_error '只允许传入一个 GitHub Actions URL'
        url_arg="$1"
        shift
        ;;
      *)
        usage_error "未知位置参数：$1"
        ;;
    esac
  done

  if [[ -n "$url_arg" ]]; then
    parse_github_url "$url_arg"
  fi

  if [[ -n "$repo" && -n "$url_repo" && "$repo" != "$url_repo" ]]; then
    usage_error "--repo ($repo) 与 URL 中的仓库 ($url_repo) 不一致"
  fi
  if [[ -z "$repo" && -n "$url_repo" ]]; then
    repo="$url_repo"
  fi

  if [[ "$auth_mode" == "anon" && "$assume_private" == true ]]; then
    usage_error '--anon 与 --private 不能同时使用'
  fi

  validate_positive_int '--limit' "$limit"
  (( limit <= 100 )) || usage_error '--limit 最大为 100'
  validate_positive_int '--tail' "$tail_lines" true

  if [[ -n "$run_id" ]]; then
    validate_positive_int '--run' "$run_id"
  fi
  if [[ -n "$job_id" ]]; then
    validate_positive_int '--job' "$job_id"
  fi
  if [[ "$latest_mode" == true && ( -n "$run_id" || -n "$job_id" ) ]]; then
    usage_error '--latest 不能与 --run 或 --job 同时使用'
  fi
  if [[ "$failed_logs" == true && -n "$job_id" && -z "$run_id" ]]; then
    fetch_logs=true
  fi
}

check_dependencies() {
  local cmd
  for cmd in jq mktemp rm date wc; do
    command -v "$cmd" >/dev/null 2>&1 || fail "缺少必要命令：$cmd"
  done
}

extract_github_repo_from_remote() {
  local remote_url="$1"
  if [[ "$remote_url" =~ ^https?://([^/@]+@)?github\.com/([^/]+)/([^/]+)$ ]]; then
    printf '%s/%s\n' "${BASH_REMATCH[2]}" "${BASH_REMATCH[3]%.git}"
    return 0
  fi
  if [[ "$remote_url" =~ ^ssh://([^/@]+@)?github\.com(:[0-9]+)?/([^/]+)/([^/]+)$ ]]; then
    printf '%s/%s\n' "${BASH_REMATCH[3]}" "${BASH_REMATCH[4]%.git}"
    return 0
  fi
  if [[ "$remote_url" =~ ^git@github\.com:([^/]+)/([^/]+)$ ]]; then
    printf '%s/%s\n' "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]%.git}"
    return 0
  fi
  return 1
}

resolve_repo() {
  if [[ -z "$repo" ]] && command -v git >/dev/null 2>&1; then
    local remote_url script_dir
    remote_url="$(git -C "$PWD" remote get-url origin 2>/dev/null || true)"
    if [[ -z "$remote_url" ]]; then
      script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
      remote_url="$(git -C "$script_dir" remote get-url origin 2>/dev/null || true)"
    fi
    if [[ -n "$remote_url" ]]; then
      repo="$(extract_github_repo_from_remote "$remote_url" || true)"
    fi
  fi

  [[ -n "$repo" ]] || fail '未能从当前 Git 仓库识别 GitHub 仓库，请通过 -R <所有者/仓库> 或 --url 指定。'
  [[ "$repo" =~ ^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$ ]] || usage_error "仓库格式无效（应为 所有者/仓库）：$repo"
}

gh_is_authenticated() {
  command -v gh >/dev/null 2>&1 || return 1
  GH_PROMPT_DISABLED=1 gh auth status --hostname github.com >/dev/null 2>&1
}

init_auth() {
  transport=""
  case "$auth_mode" in
    gh)
      command -v gh >/dev/null 2>&1 || auth_fail '未安装 gh（GitHub CLI），请先安装后执行：gh auth login'
      gh_is_authenticated || auth_fail 'gh 尚未登录 github.com，请先在终端执行：gh auth login'
      transport="gh"
      ;;
    anon)
      command -v curl >/dev/null 2>&1 || fail '匿名模式需要 curl 命令，请先安装 curl 或改用已登录的 gh'
      transport="curl"
      printf '%s当前强制使用匿名只读请求，仅可查询公开仓库且受每小时 60 次限额约束。\n' "$(note_prefix 2)" >&2
      ;;
    auto)
      if [[ "$assume_private" == true ]]; then
        command -v gh >/dev/null 2>&1 || auth_fail '--private 需要已安装并登录的 gh；请安装后执行：gh auth login'
        gh_is_authenticated || auth_fail '目标为私密仓库且当前未登录 gh，请先在终端执行：gh auth login'
        transport="gh"
      elif gh_is_authenticated; then
        transport="gh"
      else
        command -v curl >/dev/null 2>&1 || auth_fail '当前未登录 gh 且缺少 curl；请先执行 gh auth login 或安装 curl'
        transport="curl"
        printf '%s当前未检测到已登录的 gh，将使用匿名只读请求查询公开仓库；私密仓库或触发限流时请先执行：gh auth login\n' "$(warn_prefix 2)" >&2
      fi
      ;;
  esac
}

handle_anon_http_error() {
  local code="$1" header_file="$2" body_file="$3" endpoint="$4" allow_server_error="${5:-false}"
  local api_msg remaining
  api_msg="$(jq -r '.message // empty' "$body_file" 2>/dev/null || true)"
  remaining="$(grep -i '^x-ratelimit-remaining:' "$header_file" 2>/dev/null | head -n 1 | tr -d '\r' | sed -E 's/^[^:]+:[[:space:]]*//' || true)"

  case "$code" in
    500|502|504)
      if [[ "$allow_server_error" == true ]]; then
        return 20
      fi
      fail "GitHub API 服务端错误（HTTP $code${api_msg:+：$api_msg}）：$endpoint"
      ;;
    401)
      auth_fail "匿名请求未获授权（HTTP 401）：$endpoint。如目标为私密仓库，请先执行 gh auth login 登录后重试。"
      ;;
    403)
      if [[ "$remaining" == "0" || "$api_msg" == *"rate limit"* ]]; then
        auth_fail "GitHub 匿名 API 限额已用尽（HTTP 403）。请先执行 gh auth login 登录以提升限额后重试。"
      fi
      if [[ "$endpoint" == */logs ]]; then
        auth_fail "GitHub 公开仓库可匿名查看 Runs/Jobs 状态，但 /logs 纯文本日志接口要求身份认证（HTTP 403${api_msg:+：$api_msg}）；请先执行 gh auth login 后重试。"
      fi
      auth_fail "GitHub API 拒绝访问（HTTP 403${api_msg:+：$api_msg}）。请检查权限或执行 gh auth login。"
      ;;
    404)
      auth_fail "未找到资源（HTTP 404）：$endpoint。GitHub 对未认证访问私密仓库同样返回 404；如目标为私密仓库，请先执行 gh auth login 登录后重试（若为公开仓库请核对仓库名及 Run/Job ID）。"
      ;;
    *)
      fail "GitHub API 请求失败（HTTP $code${api_msg:+：$api_msg}）：$endpoint"
      ;;
  esac
}

handle_gh_api_error() {
  local err_file="$1" body_file="$2" endpoint="$3" allow_server_error="${4:-false}"
  local err_msg api_msg
  err_msg="$(tr '\n' ' ' < "$err_file" | sed -E 's/[[:space:]]+/ /g; s/[[:space:]]+$//')"
  api_msg="$(jq -r '.message // empty' "$body_file" 2>/dev/null || true)"

  if [[ "$allow_server_error" == true ]] && [[ "$err_msg" == *"HTTP 500"* || "$err_msg" == *"HTTP 502"* || "$err_msg" == *"HTTP 504"* || "$err_msg" == *"Server Error"* ]]; then
    return 20
  fi
  if [[ "$err_msg" == *"HTTP 401"* || "$err_msg" == *"Bad credentials"* || "$err_msg" == *"gh auth login"* ]]; then
    auth_fail "gh 认证失效或权限不足（HTTP 401）。请先执行 gh auth login 重新登录：$err_msg"
  fi
  if [[ "$err_msg" == *"HTTP 403"* && ( "$err_msg" == *"SAML"* || "$err_msg" == *"Resource not accessible"* || "$err_msg" == *"rate limit"* ) ]]; then
    auth_fail "gh 访问受限（HTTP 403${api_msg:+：$api_msg}）。请核对仓库授权、SSO 授权或限流状态。"
  fi
  if [[ "$err_msg" == *"HTTP 404"* ]]; then
    fail "未找到目标资源（HTTP 404）：$endpoint；请核对仓库、Run/Job ID 是否正确，以及当前 gh 凭据是否有权访问该仓库。"
  fi
  fail "gh api 请求失败（$endpoint）：${api_msg:-$err_msg}"
}

github_get_json() {
  local endpoint="$1" out_file="$2" allow_server_error="${3:-false}"
  local header_file err_file http_code url

  if [[ "$transport" == "gh" ]]; then
    err_file="$work_dir/gh_err.txt"
    if GH_PROMPT_DISABLED=1 gh api -H 'Accept: application/vnd.github+json' -H 'X-GitHub-Api-Version: 2022-11-28' -- "$endpoint" >"$out_file" 2>"$err_file"; then
      return 0
    fi
    handle_gh_api_error "$err_file" "$out_file" "$endpoint" "$allow_server_error"
  else
    header_file="$work_dir/curl_headers.txt"
    url="https://api.github.com${endpoint}"
    http_code="$(curl -sS -L --connect-timeout 15 --max-time 60 \
      -H 'Accept: application/vnd.github+json' \
      -H 'X-GitHub-Api-Version: 2022-11-28' \
      -A 'check-actions-script' \
      -D "$header_file" -o "$out_file" -w '%{http_code}' -- "$url")" || fail "请求 GitHub API 失败：$url"
    if [[ "$http_code" == "200" ]]; then
      return 0
    fi
    handle_anon_http_error "$http_code" "$header_file" "$out_file" "$endpoint" "$allow_server_error"
  fi
}

# 获取单个 Job 的纯文本日志；若 Job 尚在进行中返回 404/410，则返回状态码 10 交由上层优雅降级。
github_get_job_log() {
  local target_job_id="$1" job_status="$2" out_file="$3"
  local endpoint="/repos/$repo/actions/jobs/$target_job_id/logs"
  local header_file err_file http_code url gh_help
  local -a gh_args=(-H 'Accept: application/vnd.github+json' -H 'X-GitHub-Api-Version: 2022-11-28')

  if [[ "$transport" == "gh" ]]; then
    gh_help="$(gh api --help 2>&1 || true)"
    if [[ "$gh_help" == *"--allow-escape-sequences"* ]]; then
      gh_args+=(--allow-escape-sequences)
    fi
    err_file="$work_dir/gh_log_err.txt"
    if GH_PROMPT_DISABLED=1 gh api "${gh_args[@]}" -- "$endpoint" >"$out_file" 2>"$err_file"; then
      return 0
    fi
    if grep -qE 'HTTP 404|HTTP 410|BlobNotFound' "$err_file" 2>/dev/null; then
      if [[ "$job_status" != "completed" ]]; then
        return 10
      fi
      return 11
    fi
    handle_gh_api_error "$err_file" "$out_file" "$endpoint"
  else
    header_file="$work_dir/curl_log_headers.txt"
    url="https://api.github.com${endpoint}"
    http_code="$(curl -sS -L --connect-timeout 15 --max-time 90 \
      -H 'Accept: application/vnd.github+json' \
      -H 'X-GitHub-Api-Version: 2022-11-28' \
      -A 'check-actions-script' \
      -D "$header_file" -o "$out_file" -w '%{http_code}' -- "$url")" || fail "下载 Job 日志失败：$url"
    case "$http_code" in
      200) return 0 ;;
      404|410)
        if [[ "$job_status" != "completed" ]]; then
          return 10
        fi
        return 11
        ;;
      *)
        handle_anon_http_error "$http_code" "$header_file" "$out_file" "$endpoint"
        ;;
    esac
  fi
}

url_encode() {
  jq -rn --arg v "$1" '$v | @uri'
}

resolve_workflow_endpoint() {
  WORKFLOW_ENDPOINT="/repos/$repo/actions/runs"
  if [[ -z "$workflow_filter" ]]; then
    return 0
  fi

  local key encoded workflows_file match_id
  key="${workflow_filter#.github/workflows/}"
  if [[ "$key" =~ ^[0-9]+$ || "$key" =~ \.ya?ml$ ]]; then
    encoded="$(url_encode "$key")"
    WORKFLOW_ENDPOINT="/repos/$repo/actions/workflows/$encoded/runs"
    return 0
  fi

  workflows_file="$work_dir/workflows.json"
  github_get_json "/repos/$repo/actions/workflows?per_page=100" "$workflows_file"
  match_id="$(jq -r --arg name "$workflow_filter" '
    (.workflows // [])
    | (map(select(.name == $name or .path == $name or (.path | endswith("/" + $name)) or (.id | tostring == $name)))
       + map(select((.name | ascii_downcase) == ($name | ascii_downcase))))
    | .[0].id // empty
  ' "$workflows_file")"
  [[ -n "$match_id" ]] || fail "仓库 $repo 中未找到匹配的工作流：$workflow_filter"
  WORKFLOW_ENDPOINT="/repos/$repo/actions/workflows/$match_id/runs"
}

build_runs_query_endpoint() {
  local req_limit="$1" query=""
  resolve_workflow_endpoint
  query="per_page=$req_limit"
  if [[ -n "$branch_filter" ]]; then
    query+="&branch=$(url_encode "$branch_filter")"
  fi
  if [[ -n "$status_filter" ]]; then
    query+="&status=$(url_encode "$status_filter")"
  fi
  if [[ -n "$event_filter" ]]; then
    query+="&event=$(url_encode "$event_filter")"
  fi
  RUNS_ENDPOINT="${WORKFLOW_ENDPOINT}?${query}"
}

fetch_all_run_jobs() {
  local target_run_id="$1" out_file="$2"
  local base_path pages_list per_page
  local -a page_files=()
  if [[ -n "$attempt_num" ]]; then
    base_path="/repos/$repo/actions/runs/$target_run_id/attempts/$attempt_num/jobs"
  else
    base_path="/repos/$repo/actions/runs/$target_run_id/jobs"
  fi
  pages_list="$work_dir/job_pages_list.txt"

  for per_page in 100 10 5; do
    local page=1 fetched=0 total=0 count=0 page_file rc=0 allow_retry=false
    (( per_page <= 5 )) || allow_retry=true
    : > "$pages_list"

    while :; do
      page_file="$work_dir/jobs_ps${per_page}_page_${page}.json"
      rc=0
      github_get_json "${base_path}?per_page=${per_page}&page=${page}" "$page_file" "$allow_retry" || rc=$?
      if (( rc == 20 )); then
        printf '%s单页 %d 条触发 GitHub 服务端超时，正在缩小每页条数继续拉取……\n' "$(note_prefix 2)" "$per_page" >&2
        break
      elif (( rc != 0 )); then
        return "$rc"
      fi

      count="$(jq '.jobs | length' "$page_file")"
      total="$(jq '.total_count // 0' "$page_file")"
      printf '%s\n' "$page_file" >> "$pages_list"
      fetched=$(( fetched + count ))
      if (( count == 0 || count < per_page || (total > 0 && fetched >= total) )); then
        mapfile -t page_files < "$pages_list"
        jq -s '[ .[].jobs[] ]' "${page_files[@]}" > "$out_file"
        return 0
      fi
      page=$(( page + 1 ))
    done
  done
}

# 状态显示标签与对应 ANSI 色码映射（按你的 scripts 习惯：32 绿/31 红/33 黄/90 灰）。
status_meta() {
  local status="$1" conclusion="$2"
  case "$status" in
    completed)
      case "$conclusion" in
        success)         printf '32|成功\n' ;;
        failure)         printf '31|失败\n' ;;
        cancelled)       printf '31|已取消\n' ;;
        timed_out)       printf '31|已超时\n' ;;
        skipped)         printf '33|已跳过\n' ;;
        action_required) printf '33|待确认\n' ;;
        stale)           printf '33|已过期\n' ;;
        neutral)         printf '90|中性\n' ;;
        *)               printf '90|%s\n' "${conclusion:-未知}" ;;
      esac
      ;;
    in_progress)         printf '33|进行中\n' ;;
    queued)              printf '33|排队中\n' ;;
    requested|waiting|pending)
                         printf '33|等待中\n' ;;
    *)                   printf '90|%s\n' "${status:-未知}" ;;
  esac
}

format_badge() {
  local status="$1" conclusion="$2" target_width="${3:-6}"
  local meta code label width pad=0 colored
  meta="$(status_meta "$status" "$conclusion")"
  code="${meta%%|*}"
  label="${meta#*|}"
  width="$(wc -L <<< "$label")"
  if (( width < target_width )); then
    pad=$(( target_width - width ))
  fi
  colored="$(colorize 1 "$code" "$label")"
  printf '%s%*s' "$colored" "$pad" ''
}

to_epoch() {
  local iso="$1"
  [[ -n "$iso" && "$iso" != "null" ]] || return 1
  date -d "$iso" +%s 2>/dev/null
}

format_duration() {
  local start_iso="$1" end_iso="$2" start_s end_s diff h m s
  start_s="$(to_epoch "$start_iso")" || { printf '%s' '-'; return 0; }
  if [[ -n "$end_iso" && "$end_iso" != "null" ]]; then
    end_s="$(to_epoch "$end_iso")" || { printf '%s' '-'; return 0; }
  else
    end_s="$(date +%s)"
  fi
  diff=$(( end_s - start_s ))
  (( diff >= 0 )) || diff=0
  h=$(( diff / 3600 ))
  m=$(( (diff % 3600) / 60 ))
  s=$(( diff % 60 ))
  if (( h > 0 )); then
    printf '%dh%dm%ds' "$h" "$m" "$s"
  elif (( m > 0 )); then
    printf '%dm%ds' "$m" "$s"
  else
    printf '%ds' "$s"
  fi
}

format_time_short() {
  local iso="$1"
  [[ -n "$iso" && "$iso" != "null" ]] || { printf '%s' '-'; return 0; }
  date -d "$iso" '+%Y-%m-%d %H:%M:%S' 2>/dev/null || printf '%s' "$iso"
}

render_job_steps() {
  local job_json_file="$1" indent="$2"
  local count i step_name step_status step_conc step_start step_end badge dur
  count="$(jq '.steps | length' "$job_json_file")"
  if (( count == 0 )); then
    printf '%s%s\n' "$indent" "$(colorize 1 90 '（无 Step 记录）')"
    return 0
  fi

  local -a s_names=() s_badges=() s_durs=()
  local w max_w=0
  for (( i=0; i<count; i++ )); do
    {
      IFS= read -r -d '' step_name
      IFS= read -r -d '' step_status
      IFS= read -r -d '' step_conc
      IFS= read -r -d '' step_start
      IFS= read -r -d '' step_end
    } < <(
      jq -j --argjson i "$i" '.steps[$i] | [(.name // "-"), (.status // ""), (.conclusion // ""), (.started_at // ""), (.completed_at // "")] | .[] + "\u0000"' "$job_json_file"
    )
    badge="$(format_badge "$step_status" "$step_conc" 6)"
    dur="$(format_duration "$step_start" "$step_end")"
    w="$(wc -L <<< "$step_name")"
    (( w <= max_w )) || max_w="$w"
    s_names+=("$step_name")
    s_badges+=("$badge")
    s_durs+=("$dur")
  done

  if (( max_w > 48 )); then
    max_w=48
  fi

  for (( i=0; i<count; i++ )); do
    w="$(wc -L <<< "${s_names[$i]}")"
    local sp=0
    (( w >= max_w )) || sp=$(( max_w - w ))
    printf '%s%s  %s%*s  %s\n' \
      "$indent" \
      "${s_badges[$i]}" \
      "${s_names[$i]}" "$sp" '' \
      "$(colorize 1 90 "${s_durs[$i]}")"
  done
}

render_log_output() {
  local target_job_id="$1" job_name="$2" job_status="$3" log_file="$4" rc="$5"
  local filtered_file display_file total_lines shown_lines

  printf '\n%s %s\n' "$(header_text '[日志]')" "$(colorize 1 36 "#${target_job_id}") $job_name"

  if (( rc == 10 )); then
    printf '%s当前 Job 处于 %s 状态，GitHub REST API 暂未生成纯文本日志（HTTP 404 BlobNotFound）；请查看上方 Step 实时耗时，待 Job 结束后再使用 --logs 获取完整日志。\n' \
      "$(warn_prefix 1)" "$job_status"
    return 0
  fi
  if (( rc == 11 )); then
    printf '%s该 Job 日志不可用或已超过保留期（HTTP 404/410）。\n' "$(warn_prefix 1)"
    return 0
  fi

  filtered_file="$work_dir/log_clean_${target_job_id}.txt"
  if use_color_for_fd 1; then
    tr -d '\r' < "$log_file" | sed -E $'s/\x1B\\[[0-9;?]*[ -/]*[@-ln-z~]//g' > "$filtered_file"
  else
    tr -d '\r' < "$log_file" | sed -E $'s/\x1B\\[[0-9;?]*[ -/]*[@-~]//g' > "$filtered_file"
  fi

  if [[ -n "$grep_pattern" ]]; then
    display_file="$work_dir/log_grep_${target_job_id}.txt"
    if ! grep -inE -- "$grep_pattern" "$filtered_file" > "$display_file"; then
      printf '%s\n' "$(colorize 1 90 "（日志中未匹配到模式：$grep_pattern）")"
      return 0
    fi
  else
    display_file="$filtered_file"
  fi

  total_lines="$(wc -l < "$display_file")"
  if (( tail_lines > 0 && total_lines > tail_lines )); then
    shown_lines="$tail_lines"
    printf '%s\n' "$(colorize 1 90 "共 ${total_lines} 行，仅展示末尾 ${shown_lines} 行（可用 --tail 0 查看全部）：")"
    tail -n "$tail_lines" "$display_file"
  else
    printf '%s\n' "$(colorize 1 90 "共 ${total_lines} 行：")"
    cat "$display_file"
  fi
  if use_color_for_fd 1; then
    printf '\033[0m'
  fi
}

render_runs_list() {
  local runs_file="$1"
  local count i id name status conc branch sha event created updated_at url title badge dur
  count="$(jq '.workflow_runs | length' "$runs_file")"

  printf '%s %s  %s\n' "$(header_text '[仓库]')" "$(colorize 1 36 "$repo")" "$(colorize 1 90 "（传输：$transport）")"
  if (( count == 0 )); then
    printf '%s未查询到符合条件的 Workflow Run。\n' "$(warn_prefix 1)"
    return 0
  fi

  printf '%s\n' "$(header_text "[最近 ${count} 次 Workflow Run]")"
  for (( i=0; i<count; i++ )); do
    {
      IFS= read -r -d '' id
      IFS= read -r -d '' name
      IFS= read -r -d '' status
      IFS= read -r -d '' conc
      IFS= read -r -d '' branch
      IFS= read -r -d '' sha
      IFS= read -r -d '' event
      IFS= read -r -d '' created
      IFS= read -r -d '' updated_at
      IFS= read -r -d '' url
      IFS= read -r -d '' title
    } < <(
      jq -j --argjson i "$i" '.workflow_runs[$i] | [
        (.id | tostring),
        ((.name // "-") | split("\n")[0] | gsub("[\\r\\n]+"; " ")),
        (.status // ""),
        (.conclusion // ""),
        (.head_branch // "-"),
        ((.head_sha // "")[0:7]),
        (.event // "-"),
        (.created_at // ""),
        (.updated_at // ""),
        (.html_url // ""),
        ((.display_title // .head_commit.message // "-") | split("\n")[0] | gsub("[\\r\\n]+"; " "))
      ] | .[] + "\u0000"' "$runs_file"
    )
    badge="$(format_badge "$status" "$conc" 6)"
    dur="$(format_duration "$created" "$updated_at")"
    printf '%s  %s  %s  %s  %s\n' \
      "$badge" \
      "$(colorize 1 36 "#${id}")" \
      "$name" \
      "$(colorize 1 36 "[$branch@$sha]")" \
      "$(colorize 1 90 "${event} · ${dur} · $(format_time_short "$created")")"
    printf '        %s\n' "$title"
    printf '        %s\n' "$(colorize 1 90 "$url")"
  done
}

render_run_detail() {
  local run_file="$1" jobs_file="$2"
  local id name status conc branch sha event actor created updated url title
  {
    IFS= read -r -d '' id
    IFS= read -r -d '' name
    IFS= read -r -d '' status
    IFS= read -r -d '' conc
    IFS= read -r -d '' branch
    IFS= read -r -d '' sha
    IFS= read -r -d '' event
    IFS= read -r -d '' actor
    IFS= read -r -d '' created
    IFS= read -r -d '' updated
    IFS= read -r -d '' url
    IFS= read -r -d '' title
  } < <(
    jq -j '[
      (.id | tostring),
      ((.name // "-") | split("\n")[0] | gsub("[\\r\\n]+"; " ")),
      (.status // ""),
      (.conclusion // ""),
      (.head_branch // "-"),
      ((.head_sha // "")[0:7]),
      (.event // "-"),
      (.triggering_actor.login // .actor.login // "-"),
      (.created_at // ""),
      (.updated_at // ""),
      (.html_url // ""),
      ((.display_title // .head_commit.message // "-") | split("\n")[0] | gsub("[\\r\\n]+"; " "))
    ] | .[] + "\u0000"' "$run_file"
  )

  printf '%s %s  %s\n' "$(header_text '[仓库]')" "$(colorize 1 36 "$repo")" "$(colorize 1 90 "（传输：$transport）")"
  printf '%s %s  %s  %s  %s\n' \
    "$(header_text '[Run]')" \
    "$(format_badge "$status" "$conc" 6)" \
    "$(colorize 1 36 "#${id}")" \
    "$name" \
    "$(colorize 1 36 "[$branch@$sha]")"
  printf '提交：%s\n' "$title"
  printf '信息：%s\n' "$(colorize 1 90 "事件=${event} · 触发者=${actor} · 耗时=$(format_duration "$created" "$updated") · 创建=$(format_time_short "$created")")"
  printf '链接：%s\n' "$(colorize 1 36 "$url")"

  local total c_success c_failed c_active c_skipped c_other other_note=""
  {
    IFS= read -r -d '' total
    IFS= read -r -d '' c_success
    IFS= read -r -d '' c_failed
    IFS= read -r -d '' c_active
    IFS= read -r -d '' c_skipped
    IFS= read -r -d '' c_other
  } < <(
    jq -j '{
      total: length,
      success: ([.[] | select(.status == "completed" and .conclusion == "success")] | length),
      failed: ([.[] | select(.status == "completed" and (.conclusion == "failure" or .conclusion == "timed_out" or .conclusion == "cancelled" or .conclusion == "action_required"))] | length),
      active: ([.[] | select(.status != "completed")] | length),
      skipped: ([.[] | select(.status == "completed" and .conclusion == "skipped")] | length),
      other: ([.[] | select(.status == "completed" and (.conclusion != "success" and .conclusion != "failure" and .conclusion != "timed_out" and .conclusion != "cancelled" and .conclusion != "action_required" and .conclusion != "skipped"))] | length)
    } | [(.total | tostring), (.success | tostring), (.failed | tostring), (.active | tostring), (.skipped | tostring), (.other | tostring)] | .[] + "\u0000"' "$jobs_file"
  )

  if (( c_other > 0 )); then
    other_note=" | 其他 ${c_other}"
  fi

  printf '\n%s 总计 %s | %s | %s | %s | %s\n' \
    "$(header_text '[Jobs 汇总]')" \
    "$total" \
    "$(colorize 1 32 "成功 ${c_success}")" \
    "$(colorize 1 31 "异常 ${c_failed}")" \
    "$(colorize 1 33 "进行/排队 ${c_active}")" \
    "$(colorize 1 90 "跳过 ${c_skipped}${other_note}")"

  if (( total == 0 )); then
    printf '%s\n' "$(colorize 1 90 '（暂无 Job 记录）')"
    return 0
  fi

  local show_success=true
  if [[ "$all_jobs" == false && "$c_success" -gt 15 ]]; then
    show_success=false
  fi

  local i jid jname jstatus jconc jstart jend jurl dur badge one_job_file
  local log_targets_file="$work_dir/log_targets.bin"
  local log_target_count=0
  : > "$log_targets_file"

  for (( i=0; i<total; i++ )); do
    {
      IFS= read -r -d '' jid
      IFS= read -r -d '' jname
      IFS= read -r -d '' jstatus
      IFS= read -r -d '' jconc
      IFS= read -r -d '' jstart
      IFS= read -r -d '' jend
      IFS= read -r -d '' jurl
    } < <(
      jq -j --argjson i "$i" '.[$i] | [
        (.id | tostring),
        (.name // "-"),
        (.status // ""),
        (.conclusion // ""),
        (.started_at // ""),
        (.completed_at // ""),
        (.html_url // "")
      ] | .[] + "\u0000"' "$jobs_file"
    )

    local is_problem=false is_active=false is_skipped=false is_success=false
    if [[ "$jstatus" != "completed" ]]; then
      is_active=true
    else
      case "$jconc" in
        success) is_success=true ;;
        skipped) is_skipped=true ;;
        *) is_problem=true ;;
      esac
    fi

    if [[ "$is_problem" == true ]] && [[ "$failed_logs" == true || "$fetch_logs" == true ]]; then
      printf '%s\0%s\0%s\0' "$jid" "$jname" "$jstatus" >> "$log_targets_file"
      log_target_count=$(( log_target_count + 1 ))
    elif [[ "$fetch_logs" == true && "$failed_logs" == false && "$is_skipped" == false ]]; then
      if [[ "$is_active" == true ]] || (( total <= 3 )); then
        printf '%s\0%s\0%s\0' "$jid" "$jname" "$jstatus" >> "$log_targets_file"
        log_target_count=$(( log_target_count + 1 ))
      fi
    fi

    if [[ "$is_skipped" == true && "$show_skipped" == false ]]; then
      continue
    fi
    if [[ "$is_success" == true && "$show_success" == false ]]; then
      continue
    fi

    badge="$(format_badge "$jstatus" "$jconc" 6)"
    dur="$(format_duration "$jstart" "$jend")"
    printf '%s  %s  %s  %s\n' \
      "$badge" \
      "$(colorize 1 36 "#${jid}")" \
      "$jname" \
      "$(colorize 1 90 "${dur}")"

    if [[ "$show_steps" == true || "$is_problem" == true || "$is_active" == true ]]; then
      one_job_file="$work_dir/job_item_${i}.json"
      jq --argjson i "$i" '.[$i]' "$jobs_file" > "$one_job_file"
      render_job_steps "$one_job_file" '          '
    fi
  done

  if [[ "$show_success" == false ]]; then
    printf '%s\n' "$(colorize 1 90 "（已折叠 ${c_success} 个成功 Job；加 --all-jobs 可全部展开）")"
  fi
  if [[ "$show_skipped" == false && "$c_skipped" -gt 0 ]]; then
    printf '%s\n' "$(colorize 1 90 "（已折叠 ${c_skipped} 个跳过 Job；加 --show-skipped 可全部展开）")"
  fi

  if (( log_target_count > 0 )); then
    if (( log_target_count > 5 )); then
      printf '\n%s待抓取日志的 Job 共有 %d 个；为避免刷屏，请使用 --job <JobID> --logs 定向抓取。\n' \
        "$(warn_prefix 1)" "$log_target_count"
    else
      local tj_id tj_name tj_status log_file log_rc
      while IFS= read -r -d '' tj_id && IFS= read -r -d '' tj_name && IFS= read -r -d '' tj_status; do
        log_file="$work_dir/job_log_${tj_id}.txt"
        log_rc=0
        github_get_job_log "$tj_id" "$tj_status" "$log_file" || log_rc=$?
        render_log_output "$tj_id" "$tj_name" "$tj_status" "$log_file" "$log_rc"
      done < "$log_targets_file"
    fi
  elif [[ "$fetch_logs" == true && "$failed_logs" == false ]]; then
    printf '\n%s当前 Run 包含 %d 个 Job，请指定 --failed-logs 或 --job <JobID> --logs。\n' "$(note_prefix 1)" "$total"
  fi
}

render_job_detail() {
  local job_file="$1"
  local jid jname jstatus jconc jstart jend jurl jrun_id dur badge
  {
    IFS= read -r -d '' jid
    IFS= read -r -d '' jname
    IFS= read -r -d '' jstatus
    IFS= read -r -d '' jconc
    IFS= read -r -d '' jstart
    IFS= read -r -d '' jend
    IFS= read -r -d '' jurl
    IFS= read -r -d '' jrun_id
  } < <(
    jq -j '[
      (.id | tostring),
      (.name // "-"),
      (.status // ""),
      (.conclusion // ""),
      (.started_at // ""),
      (.completed_at // ""),
      (.html_url // ""),
      (.run_id | tostring)
    ] | .[] + "\u0000"' "$job_file"
  )

  badge="$(format_badge "$jstatus" "$jconc" 6)"
  dur="$(format_duration "$jstart" "$jend")"

  printf '%s %s  %s\n' "$(header_text '[仓库]')" "$(colorize 1 36 "$repo")" "$(colorize 1 90 "（传输：$transport）")"
  printf '%s %s  %s  %s  %s\n' \
    "$(header_text '[Job]')" \
    "$badge" \
    "$(colorize 1 36 "#${jid}")" \
    "$jname" \
    "$(colorize 1 90 "所属 Run #${jrun_id} · 耗时=${dur}")"
  printf '链接：%s\n' "$(colorize 1 36 "$jurl")"
  printf '\n%s\n' "$(header_text '[Steps]')"
  render_job_steps "$job_file" '  '

  if [[ "$fetch_logs" == true || "$failed_logs" == true ]]; then
    local log_file="$work_dir/job_log_${jid}.txt" log_rc=0
    github_get_job_log "$jid" "$jstatus" "$log_file" || log_rc=$?
    render_log_output "$jid" "$jname" "$jstatus" "$log_file" "$log_rc"
  fi
}

emit_json_list() {
  local runs_file="$1"
  jq --arg repo "$repo" --arg transport "$transport" '
    {
      repository: $repo,
      auth_transport: $transport,
      mode: "list",
      total_count: (.total_count // (.workflow_runs | length)),
      workflow_runs: (.workflow_runs // [])
    }
  ' "$runs_file"
}

emit_json_run() {
  local run_file="$1" jobs_file="$2"
  jq --arg repo "$repo" --arg transport "$transport" --slurpfile jobs "$jobs_file" '
    {
      repository: $repo,
      auth_transport: $transport,
      mode: "run",
      run: .,
      jobs: ($jobs[0] // [])
    }
  ' "$run_file"
}

emit_json_job() {
  local job_file="$1"
  local jid jstatus log_status="skipped" clean_log_file
  jid="$(jq -r '.id' "$job_file")"
  jstatus="$(jq -r '.status // ""' "$job_file")"
  clean_log_file="$work_dir/job_log_clean_${jid}.txt"
  : > "$clean_log_file"
  if [[ "$fetch_logs" == true || "$failed_logs" == true ]]; then
    local log_file="$work_dir/job_log_${jid}.txt" log_rc=0
    github_get_job_log "$jid" "$jstatus" "$log_file" || log_rc=$?
    if (( log_rc == 0 )); then
      log_status="ok"
      tr -d '\r' < "$log_file" > "$clean_log_file"
    elif (( log_rc == 10 )); then
      log_status="in_progress_unavailable"
    else
      log_status="unavailable"
    fi
  fi
  jq --arg repo "$repo" --arg transport "$transport" --arg log_status "$log_status" --rawfile log_text "$clean_log_file" '
    {
      repository: $repo,
      auth_transport: $transport,
      mode: "job",
      job: .,
      log_status: $log_status,
      log: (if $log_status == "ok" then $log_text else null end)
    }
  ' "$job_file"
}

cleanup() {
  if [[ -n "${work_dir:-}" && -d "$work_dir" ]]; then
    rm -rf -- "$work_dir"
  fi
}

main() {
  parse_args "$@"
  check_dependencies
  work_dir="$(mktemp -d)"
  trap cleanup EXIT

  resolve_repo
  init_auth

  if [[ -n "$job_id" ]]; then
    local job_file="$work_dir/job.json"
    github_get_json "/repos/$repo/actions/jobs/$job_id" "$job_file"
    if [[ "$json_mode" == true ]]; then
      emit_json_job "$job_file"
    else
      render_job_detail "$job_file"
    fi
    return 0
  fi

  if [[ "$latest_mode" == true ]]; then
    local latest_list_file="$work_dir/latest_runs.json"
    build_runs_query_endpoint 1
    github_get_json "$RUNS_ENDPOINT" "$latest_list_file"
    run_id="$(jq -r '.workflow_runs[0].id // empty' "$latest_list_file")"
    if [[ -z "$run_id" ]]; then
      if [[ "$json_mode" == true ]]; then
        emit_json_list "$latest_list_file"
      else
        render_runs_list "$latest_list_file"
      fi
      return 0
    fi
  fi

  if [[ -n "$run_id" ]]; then
    local run_file="$work_dir/run.json" jobs_file="$work_dir/jobs.json"
    github_get_json "/repos/$repo/actions/runs/$run_id" "$run_file"
    fetch_all_run_jobs "$run_id" "$jobs_file"
    if [[ "$json_mode" == true ]]; then
      emit_json_run "$run_file" "$jobs_file"
    else
      render_run_detail "$run_file" "$jobs_file"
    fi
    return 0
  fi

  local runs_file="$work_dir/runs.json"
  build_runs_query_endpoint "$limit"
  github_get_json "$RUNS_ENDPOINT" "$runs_file"
  if [[ "$json_mode" == true ]]; then
    emit_json_list "$runs_file"
  else
    render_runs_list "$runs_file"
  fi
}

main "$@"
