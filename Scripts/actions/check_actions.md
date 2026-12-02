# 只读查询 GitHub Actions 状态与日志

## 用途与影响

入口：[check_actions.sh](./check_actions.sh)。以严格只读方式查询 GitHub Actions Workflow Runs、Job 分页汇总、Step 耗时与纯文本日志。

脚本本身完全仓库无关，不写死仓库名、分支、个人路径或认证凭据，可直接原样复制到其他公开或私密 Git 仓库中使用（复制后遵守目标仓库自己的规则）。脚本只发送只读 GET 请求，不会触发、重跑或取消任何工作流，不下载构建产物，也不轮询等待任务结束。

## 运行条件

- Bash 4.4+、`jq`、`date`、`wc` 等常用 Linux 工具。
- 已登录 GitHub CLI（`gh`）时优先走 `gh api`；未登录时仅在公开仓库的 Runs/Jobs/Steps 元数据查询自动回退到匿名 `curl` 只读请求（需安装 `curl`，且受每小时 60 次匿名限额约束）。GitHub 对纯文本 `/logs` 日志接口即使在公开仓库也要求身份认证。
- 目标为**私密仓库**、需要拉取纯文本日志或传入 `--private` / `--gh` 时，必须先在终端完成 `gh auth login` 认证；未登录或匿名请求遇到无权访问的 `401`/`403`/`404` 时返回退出码 `3` 并提示登录。
- 默认从当前工作目录所在 Git 仓库解析 `origin`（若当前目录不在仓库中，则回退解析脚本自身所在仓库）；也可通过 `-R` 或 `--url` 跨仓库查询。

## 使用方法

在任意仓库目录或脚本目录运行，按实际仓库与 ID 替换占位参数：

```bash
# 查看离线帮助，不访问网络或仓库
./Scripts/actions/check_actions.sh --help

# 查看当前仓库最近 5 次 Workflow Run
./Scripts/actions/check_actions.sh

# 展开最新一次匹配 Run 的 Job 状态（例如只看指定分支或工作流）
./Scripts/actions/check_actions.sh --latest -b main -w build.yml

# 直接通过 Actions Run/Job 网页链接查询，并抓取出错 Job 末尾日志
./Scripts/actions/check_actions.sh --url "https://github.com/<所有者>/<仓库>/actions/runs/<RunID>" --failed-logs

# 查看单个 Job 的 Step 耗时与末尾 120 行日志
./Scripts/actions/check_actions.sh --job <JobID> --logs --tail 120

# 明确查询私密仓库（未登录 gh 时将提示先运行 gh auth login 并退出码 3）
./Scripts/actions/check_actions.sh --private -R "<所有者>/<私密仓库>" --latest
```

## 参数说明

| 参数 | 行为 |
| --- | --- |
| `-R`、`--repo <所有者/仓库>` | 显式指定目标 GitHub 仓库（不依赖当前目录 Git 远端）。 |
| `--url <URL>`（或直接传入 URL） | 自动识别 GitHub Actions 仓库、Workflow、Run ID、Attempt 与 Job ID。 |
| `--run <RunID>` | 查看指定 Run 基本信息及全部分页 Job 汇总。 |
| `--job <JobID>` | 查看指定 Job 的 Step 明细与耗时。 |
| `--latest` | 获取最新一条匹配 Run 并直接展开其 Job 汇总。 |
| `-n`、`--limit <数量>` | 列表模式返回的 Run 条数（1–100，默认 `5`）。 |
| `-w`、`--workflow <文件名\|名称>` | 按工作流文件名（如 `build.yml`）或工作流名称筛选。 |
| `-b`、`--branch <分支>` | 按分支名称筛选 Run。 |
| `-s`、`--status <状态>` | 按运行状态或结论筛选（如 `failure`、`in_progress`、`success`）。 |
| `-e`、`--event <事件>` | 按触发事件筛选（如 `push`、`workflow_dispatch`）。 |
| `--all-jobs` | 展开全部成功 Job；默认成功数超过 15 项时折叠汇总，避免大矩阵刷屏。 |
| `--show-skipped` | 展开 `skipped` 项；默认仅显示跳过总数。 |
| `--steps` | 为展开的每个 Job 一并列出 Step 列表与耗时（异常及进行中 Job 默认展示）。 |
| `--logs`、`--failed-logs` | 抓取指定 Job 或失败 Job 的纯文本日志（需已登录 `gh`）；若 Job 仍在 `in_progress`，遇到 `404 BlobNotFound` 时优雅降级为实时 Step 状态提示。 |
| `--tail <行数>`、`--grep <正则>` | 控制单份日志截取末尾行数（默认 `80`，`0` 为全文）或按扩展正则筛选日志行。 |
| `--json` | 输出结构化 JSON，便于外层脚本或 AI 解析。 |
| `--color <auto\|always\|never>` | 默认 `auto` 仅在交互终端给状态关键字和编号着色；管道、重定向、设了 `NO_COLOR` 或 `TERM=dumb` 时自动输出纯文本。 |
| `--auto` / `--gh` / `--anon` / `--private` | 选择认证方式。`--anon` 仅支持公开仓库 Runs/Jobs/Steps，不支持 `/logs`；`--private` 要求已登录 `gh` 且不回退匿名请求；`--anon` 与 `--private` 互斥。 |
| `--help`、`-h`、`/help` | 输出完整用法说明。 |

## 执行结果

| 退出码 | 说明 |
| --- | --- |
| `0` | 查询完成或显示帮助。目标 Run 或 Job 本身失败时也会正常输出红色标记结论并返回 `0`。 |
| `1` | 网络异常、缺少依赖或已登录 `gh` 后仍返回 404/API 报错。 |
| `2` | 命令行参数错误、互斥选项冲突或仓库/ID 格式错误。 |
| `3` | 需要认证或重新登录（例如 `--private` 未登录 `gh`，或未登录遇到疑似私密仓库/限流的 `401`/`403`/`404`）。 |

返回 [Actions 索引](./README.md) 或 [维护脚本总索引](../README.md)。
