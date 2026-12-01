#!/usr/bin/env bash
set -Eeuo pipefail

# 检查构建类型并映射对应工作流与全量手动触发标题。
TARGET="${1:-}"
case "$TARGET" in
  appimage)
    WORKFLOW="build.yml"
    FULL_DISPATCH_TITLE="Build all AppImages"
    ;;
  runimage)
    WORKFLOW="build_runimage.yml"
    FULL_DISPATCH_TITLE="Build all RunImages"
    ;;
  termux)
    WORKFLOW="termux.yml"
    FULL_DISPATCH_TITLE="Build all Termux tools"
    ;;
  *)
    printf '错误：不支持的构建类型：%s\n' "$TARGET" >&2
    exit 1
    ;;
esac

TODAY_UTC="$(date -u '+%Y-%m-%d')"
DAY_START="${TODAY_UTC}T00:00:00Z"
CURRENT_RUN_ID="${GITHUB_RUN_ID:-}"
ENDPOINT="repos/${GITHUB_REPOSITORY}/actions/workflows/${WORKFLOW}/runs?branch=main&created=%3E%3D${TODAY_UTC}&per_page=100"

# 查询 UTC 当天运行记录，仅对临时服务端或限流错误重试。
RUNS_JSON=""
for attempt in 1 2 3; do
  if RUNS_JSON="$(gh api --paginate --slurp -H 'Cache-Control: no-cache' "$ENDPOINT" 2>&1)"; then
    break
  fi
  printf '查询 %s 当日运行记录失败（第 %d/3 次）：%s\n' "$WORKFLOW" "$attempt" "$RUNS_JSON" >&2
  if (( attempt == 3 )) || ! grep -Eq 'HTTP (408|429|5[0-9]{2})|unexpected end of JSON input' <<< "$RUNS_JSON"; then
    exit 1
  fi
  sleep $((attempt * 2))
done

# 检查是否存在除当前运行之外的当日全量构建（不含已取消记录）。
jq -r \
  --arg current_run_id "$CURRENT_RUN_ID" \
  --arg day_start "$DAY_START" \
  --arg full_title "$FULL_DISPATCH_TITLE" '
  if any(
    .[].workflow_runs[];
    (.id | tostring) != $current_run_id
    and (.created_at | type == "string")
    and (.created_at >= $day_start)
    and ((.conclusion // "") != "cancelled")
    and (
      .event == "schedule"
      or (.event == "workflow_dispatch" and .display_title == $full_title)
    )
  ) then
    "true"
  else
    "false"
  end
' <<< "$RUNS_JSON"
