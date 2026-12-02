# 删除整个 Release

## 用途与影响

入口：[delete_release.sh](./delete_release.sh)。

脚本用于预览或删除指定 GitHub.com 仓库中某个明确标签对应的**整个 Release**（连同该 Release 下的全部附件），可选通过 `--delete-tag` 一并删除远端对应的 Git Tag。脚本不修改本地或远端 Git 仓库文件，也不自动改写版本清单文件。

- 仅需删除某个 Release 中的单个附件时，改用 [delete_asset.md](./delete_asset.md)，不要使用本脚本。
- 本脚本完全独立且不绑定具体仓库，可直接复制到其他 GitHub 仓库复用。

## 运行条件

需要 Bash、GitHub CLI（`gh`）和 `jq`，以及运行环境已有的 GitHub.com 认证和目标仓库的发布写权限（在 Actions 中支持 `GH_TOKEN`，对应 `contents: write`）。脚本只检查已有依赖与认证，不安装软件、不自动登录，也不输出账户或凭据信息。

## 使用方法

在 Linux 终端中执行，先将 `<所有者>/<仓库>` 与 `<Release 标签>` 替换为已核实的实际值：

```bash
# 查看参数和退出码说明；不查询、不删除。
bash Scripts/release/delete_release.sh --help

# 只读预览目标 Release 信息、附件清单与远端 Tag 状态，不执行删除。
bash Scripts/release/delete_release.sh --repo "<所有者>/<仓库>" --tag "<Release 标签>" --preview

# 确认后删除整个 Release，默认保留远端 Git Tag。
bash Scripts/release/delete_release.sh --repo "<所有者>/<仓库>" --tag "<Release 标签>" --yes

# 确认后删除整个 Release，并一并删除远端对应的 Git Tag。
bash Scripts/release/delete_release.sh --repo "<所有者>/<仓库>" --tag "<Release 标签>" --delete-tag --yes
```

## 参数说明

| 参数 | 要求 |
| --- | --- |
| `--repo` | 必填，格式为 `OWNER/REPO`；固定请求 GitHub.com，不读取当前目录的 Git remote 或 `GH_HOST` 作为目标 |
| `--tag` | 必填，已核实的已发布 Release 标签（含预发布；草稿 Release 无法通过标签接口定位）；不自动选择“最新 Release” |
| `--delete-tag` | 可选；在确认 Release 已删除后再删除远端 `refs/tags/<Release 标签>`，不传时保留 Tag |
| `--preview` | 只读预览目标 Release、完整附件清单与远端 Tag 状态；与 `--yes` 互斥 |
| `--yes` | 确认执行删除；与 `--preview` 互斥，未传入 `--preview` 且缺少 `--yes` 时直接拒绝退出 |
| `--help` | 显示用法后退出，无需依赖或认证 |

未知、重复、缺值、空值、以短横线开头或含控制字符的参数会被拒绝（退出码 `2`）。

## 执行结果

执行过程：

1. 通过标签精确查询目标 Release 的元数据与 ID，并完整分页读取其下全部附件清单。
2. 传入 `--preview` 时，输出 Release 状态、附件数量与名称列表、远端 Tag 状态及计划动作后退出，不执行任何写入。
3. 传入 `--yes` 时，再次核对标签仍指向同一 Release ID，按 ID 发出一次删除请求；随后分别复查该 Release ID 与标签接口，只有两者均返回 404 才确认 Release 已删除。
4. 同时传入 `--delete-tag` 时，在确认 Release 已移除后再删除远端 `refs/tags/<Release 标签>`，并重新查询该引用返回 404 才确认完成。

退出码为 `0` 表示预览完成、删除后复查通过或完整查询确认目标原本不存在；参数错误为 `2`；其余 API、网络、并发替换或复查失败均返回非零，不会将查询失败或未确认状态当作成功。

实现使用 [gh api](https://cli.github.com/manual/gh_api) 与 GitHub REST API 的 [删除 Release](https://docs.github.com/en/rest/releases/releases#delete-a-release) 及 [删除 Git 引用](https://docs.github.com/en/rest/git/refs#delete-a-reference) 接口，按本次查询所得的 Release ID 删除，避免误删并发新建的同名 Release。

返回 [Release 脚本索引](./README.md)；公开内容约定见 [维护脚本总索引](../README.md#公开内容约定)。
