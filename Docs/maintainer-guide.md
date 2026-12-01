# Linux Packaging 维护者指南

这份文档面向仓库维护者，用于快速判断打包路线、找到正确入口并完成提交前核对。它不是 AI 规则的精简版，也不覆盖单个应用的技术细节。

强制规则以 [AGENTS.md](../AGENTS.md) 为准。某个应用的遗留事项、打包方式、稳定基线和修复历史以该应用目录的 `README.md` 为准，不要记在根 README。

## 文档怎么分工

| 文档 | 用途 | 是否保存具体应用细节 |
| --- | --- | --- |
| 根目录 `README.md` | 仓库入口和手动构建入口 | 不再写待办、故障和修复记录 |
| `AGENTS.md` | 所有 AI 必须全文阅读的完整强制规范 | 保存跨应用规则、例外和禁止方向 |
| `Docs/maintainer-guide.md` | 人工维护时的路线导航、顺序和检查清单 | 不保存容易过期的单个应用实现 |
| `<应用目录>/README.md` | 当前应用的技术栈、上游、打包方式、运行要求、检查和修复历史 | 保存该应用的完整稳定基线 |

不要建立内容随意堆放的 `note/` 目录，也不要把旧命令合集、万能 AppRun、临时排障命令或个人电脑环境直接提交到仓库。能够长期复用的跨应用结论写入 `AGENTS.md`；只属于一个应用的结论写入该应用 README；仍未确认的个人草稿留在仓库外。

## 仓库脚本怎么分工

| 目录 | 用途 |
| --- | --- |
| `Scripts/` | 经授权后明确调用的仓库维护工具。分类、入口和运行方式见 [总索引](../Scripts/README.md) |
| `Common/` | 应用构建复用的下载、校验、安装、解包与打包公共入口 |
| `.github/scripts/` | GitHub Actions 调度、构建和发布使用的脚本 |

维护工具统一按总索引、分类索引、同名脚本说明组织；新增脚本同步登记，具体命令、参数和执行结果写在对应说明中。归档项目先阅读 [归档与恢复说明](../Archive/README.md)，再使用 [统一归档脚本](../Scripts/archive/archive_apps.md)预览和执行；该入口已复用附件删除与版本清理机制。只删除单个 Release 附件时，使用 [delete_asset.md](../Scripts/release/delete_asset.md)中的独立入口。

公共代码和示例只使用通用参数或占位符；不要提交个人路径、账号配置、凭据或本机日志。维护工具保持显式调用，不自动加入应用构建或定时任务。

## 应用自带静态资源怎么放

本仓库统一使用 `<应用目录>/resources/` 保存自行维护或随应用目录附带的 desktop、SVG / PNG / XPM 图标等静态资源，目录名用复数 `resources`。例如：

```text
<应用目录>/
├── build_<应用>.sh
├── README.md
└── resources/
    ├── <应用>.desktop
    └── <图标>.svg
```

构建脚本从该目录读取；成品内部仍按打包工具和应用所需的 desktop / icon 布局安装。上游安装包已经包含的资源继续按原结构直接使用，不为归类额外保存一份，也不要求没有自带资源的应用创建空目录。

移动仓库资源时，同步检查 `ICON`、`DESKTOP`、复制源路径、功能文件版本指纹和应用 README，保留成品中的文件名、`Icon`、`Exec` 和运行时读取位置。补丁、构建脚本和启动脚本继续按各自职责保存。本约定随新建或用户明确要求的整理任务执行，不主动批量改动其他稳定应用。完整规则见 [AGENTS.md](../AGENTS.md#仓库自带静态资源统一放-resources)。

## 开始前先判断任务类型

| 任务 | 先看什么 | 主要结果 |
| --- | --- | --- |
| 新增应用 | `AGENTS.md`、2～3 个同技术栈应用、统一 workflow 和应用清单 | 新应用目录、构建脚本、README、正式 workflow 接入 |
| 修复已有应用 | 应用 README 及其链接的待办和专项记录、当前脚本、相关 workflow、已有日志或产物 | 在稳定基线上做最小修复并追加修复记录 |
| 只做检查 | 应用 README、脚本、workflow、已有构建和产物证据 | 把检查范围、证据、结论和未确认项写入应用 README |
| 从其他仓库迁移 | 源仓库完整文件树、源 workflow、成功记录、许可证和本仓库同类实现 | 先原样迁移并核对 SHA，再做本仓库适配 |
| 归档或恢复应用 | 应用 README、归档与恢复说明、统一归档脚本说明 | 保留完整目录及历史，同步构建登记、索引、发布附件和版本条目；恢复前核对原故障与待办 |
| Release 或版本清单问题 | 根 README 的 Release 章节、相关 workflow、共享发布 action | 只处理当前软件，保持每个 Build 独立即时写入自己的版本条目 |

## 打包路线怎么选

先确认上游包格式、程序技术栈、ELF 依赖、插件或 `dlopen` 依赖、目标架构、glibc / loader 要求和相近项目的稳定做法。已有应用已经确认有效的路线不因个人偏好更换。

| 路线 | 适合场景 | 构建环境与最终产物 |
| --- | --- | --- |
| 上游官方 AppImage 原样同步 | 上游已有正式 AppImage，当前没有必须修复的问题 | 动态取得并校验上游资产，保持内容不变，以仓库稳定资产名发布 |
| quick-sharun / sharun | Arch 官方仓库或 AUR 可安装、标准 `/usr/bin` 入口，或已有同类应用使用该路线 | 实际依赖收集和 AppDir 构建在 Arch Linux 完成，由 quick-sharun 生成 AppImage |
| linuxdeploy + 官方 appimagetool | Ubuntu / Debian 来源、需要 linuxdeploy 收集 ELF 依赖，或需要 Qt / GTK / GStreamer 输入插件 | 在 Ubuntu 中用 linuxdeploy 整理 AppDir，最后单独使用官方 appimagetool 和明确 runtime 封装 |
| 官方 appimagetool 直接封装 | 上游或现有逻辑已经提供完整 AppDir，依赖无需再自动收集 | appimagetool 只负责把完整 AppDir 转为 AppImage |
| 专用打包流程 | 官方构建入口、套件结构、共享运行组件或分阶段部署超出现有模板的适用范围 | 按 [AGENTS.md](../AGENTS.md) 取得本次授权，复用适用的公共入口。构建方式和验收状态记入应用 README，并在[专用打包流程](./packaging-classification.md#专用打包流程)登记 |
| RunImage | 需要共享运行环境或项目已经采用 RunImage | 使用 `.github/workflows/build_runimage.yml`，不要混入普通 AppImage workflow |
| Termux 原生工具 | Android / Termux 原生工具 | 使用 `.github/workflows/termux.yml` 和 `termux/<工具名>/` |

打包分类记录构建方式，应用清单中的 `kind` 用于 GitHub Actions 调度。

选定路线后，按技术栈核对适用的参考脚本。直接 appimagetool 以 Kitty 为底稿，linuxdeploy 按 GTK、Qt 或 CLI / 无框架插件分别参考 Joplin、XnView MP 或 MediaInfo。直接封装也需核对三份 linuxdeploy 脚本中适用的共用段。参见[四个通用标准参考](../linuxdeploy_projects.md#四个通用标准参考)。

### linuxdeploy 插件

- Qt 应用按实际 Qt 主版本选择 `linuxdeploy-plugin-qt`，通过 `--plugin qt` 部署 Qt plugins、QML 和翻译；非 Qt 应用不添加。
- GTK、GStreamer 等输入插件也只在技术栈和证据需要时启用，不能为了“打得更全”一次加入全部插件。新增、迁移或重做 GTK 项目时必须用 `Common/linuxdeploy/prepare_linuxdeploy_tools.sh` 的 `gtk` 模式取得插件，因为它会校验官方文件并在上游仍遗漏时补入 GIO dynamic modules；不要直接下载未修补的官方 GTK 脚本。
- `linuxdeploy-plugin-native_packages` 用于输出 DEB / RPM，不是 AppImage 依赖收集插件。
- `linuxdeploy-plugin-appimage` 对应 `--output appimage`。本仓库的 linuxdeploy 路线不使用它作为最终封装，继续单独调用官方 appimagetool。

### AppRun 与 libunionpreload

- 自定义 AppRun 完整内联在 `build_*.sh`。仅正文过长且经用户批准、已记录的情况可独立保存。见 [AppRun 内联规则](../linuxdeploy_projects.md#apprun-与框架配置)。

- AppRun 只保留当前应用需要的入口和环境，不使用万能模板，不统一强制语言、浏览器、主题、显示后端、字体 DPI、输入法或用户目录。
- `PATH`、`LD_LIBRARY_PATH`、`XDG_DATA_DIRS`、Qt / QML / GTK 路径变量的用途，以及首次打包时的 linuxdeploy 路径整理方式，见 [AppRun 路径型环境变量说明](./apprun-path-environment.md)。首次成品尚未由用户确认时保留 `normalize_apprun_paths.sh`；确认没有问题后，通过当前仓库 Release 成品的实际解包结果或用户提供的最终成品解包截图取得已确认的路径型 export，原样固化到构建脚本生成的根 AppRun，再删除整理调用并同步应用 README。
- 启动链只保留一条真实可到达的 `exec ... "$@"`，路径和参数必须正确引用。
- 程序确实写死 `/usr`、`/opt`、`/lib` 等绝对路径，且普通 RPATH、搜索路径或小范围 wrapper 无法解决时，可以评估 libunionpreload。
- libunionpreload 不是 mount、真正的 union filesystem 或安全沙箱。使用前必须核对动态链接方式、架构、glibc ABI、子进程传播、文件写入和许可证要求。

## 新增或重做应用的顺序

### 标准落地六步（维护者与后续 AI 通用）

1. **两项来源核实与前置阅读**：先读 [AGENTS.md](../AGENTS.md)、同技术栈 2～3 个成熟应用，以及[上游打包参考索引](./upstream-packaging-index.md)；新应用必须先核对最新官方来源、同应用 AUR `PKGBUILD` 与 `pkgforge-dev/Anylinux-AppImages`（无对应仓库也需注明检索结果），确认主程序路径、`.desktop`、`Icon`、协议与版本读取方式。
2. **选用固定 13 份模板之一准备脚本**：模板清单见 [Templates/README.md](../Templates/README.md)。默认按[构建脚本生成器](../Scripts/build/generate_build_script.md)参数生成；在个人电脑本地仓库工作区按[本地直接最终版例外](../AGENTS.md#永久规则按标准重写先备份旧版再全新生成按证据恢复专属处理不可豁免)明确授权后，可直接以选定模板为底稿写出最终 `build_<应用>.sh`（权限 `100755`）。所有下载与解包只允许单行调用 [Common/](../Common/README.md) 公共入口；模板无法覆盖时，先获批再登记为[专用打包流程](./packaging-classification.md#专用打包流程)。
3. **补齐应用目录文档**：写入 `<应用目录>/README.md`（来源、技术栈、打包方式、版本元数据、运行方法）；存在模板外处理、固定配置或 `pkgforge-dev` 对照时，在 `<应用目录>/docs/` 补充 `template-deviations.md`、`hardcoded.md` 或 `pkgforge-differences.md`，并在代码处使用 `# 本程序专属处理：` 标注用途。
4. **同步登记 4 处全局入口（缺一不可）**：
   - [应用清单](../.github/appimage-apps.json)：标准 Arch / `quick-sharun` 设为 `"kind": "standard"` 自动进入 `build_standard` 矩阵；Ubuntu 或需要独立环境的设为 `"kind": "special"`。
   - [Build AppImages 工作流](../.github/workflows/build.yml)：将 `<应用目录>/build_<应用>.sh` 按字母序加入 `workflow_dispatch.inputs.script_to_build.options`；`special` 应用还须维护独立 `build_<key>` Job，上传步统一调用 `"$GITHUB_WORKSPACE/Common/github/publish_release_asset.sh"`，版本步调用 `./.github/actions/publish-software-versions`。
   - [打包分类](./packaging-classification.md)：归入对应模板或专用分类。
   - [上游打包参考索引](./upstream-packaging-index.md)：登记官方来源与参考对照。
5. **检查并一次性推送到 `main`**：先取得修改与推送授权，核对完整 `git diff`、相对链接与权限（`100755` / `100644`），再用统一入口 [sync_repo.sh](../Scripts/sync/sync_repo.md) 执行 `./Scripts/sync/sync_repo.sh push -m "<提交说明>" -- "<文件...>"` 推送到 `main`；推送后不轮询或等待 Actions。
6. **实机验证后收尾**：Actions 构建完并经用户实机运行确认后，按[实机验证通过记录模板](./templates/documentation/real-machine-validation.md)（可用 [format_submission](../Scripts/commit/format_submission.md) 生成）更新 `<应用目录>/README.md`，删掉过时的“待验证”表述，若此前留有 `build_*_old.sh` 则同次提交删除并清理全仓备份引用。

### 交给其他 AI 接手时的标准口令

新任务交给其他 AI 时，可直接附带以下边界说明：

> 在 `/home/user/Project/linux-packaging` 本地工作区先只读核查 `AGENTS.md`、`Docs/maintainer-guide.md` 与目标应用目录；先列明精确修改清单并等待确认后再改文件；下载统一通过 `Common/`；改完核对完整 diff、相对链接与文件模式，再经 `./Scripts/sync/sync_repo.sh push` 推送到 `main`，不等待或轮询 Actions。

### 构建细则补充

1. 阅读该应用目录 README 里的搁置说明，确认这次任务没有被明确要求先停住。
2. 阅读 2～3 个同技术栈、同包格式的成熟应用，不把其他项目的特殊 workaround 整段复制过来。
3. 核对上游官方来源、许可证、目标架构和最新稳定版获取方式；应用版本默认必须动态获取。
4. 确定唯一打包路线和对应构建环境，先采用最小基础依赖和最短打包链路。
5. 准备 desktop、图标、真实程序入口和必要资源，保持上游目录布局，不盲目复制整个 `/usr/lib` 或 plugin 树。
6. 只在日志、ELF、上游元数据或真实运行反馈证明缺失时，补入当前根因所需的最小依赖。
7. 生成最终 AppImage 后写出 `version.txt`，版本必须来自本次实际打包的上游版本。
8. 标准应用写入 `.github/appimage-apps.json`；构建环境或步骤不同的特例才在 `build.yml` 中维护独立 Job。
9. 同步维护应用 README，说明上游、技术栈、打包方式、运行要求、证据状态和已完成修复。
10. 提交前检查完整 diff、文件路径、引用、权限、YAML / JSON / Shell 语法关系和 workflow 入口，不用 GitHub Actions 失败结果反复试错。

AUR 同名单包且唯一架构专用 DEB 的来源解析调用 `Common/aur/resolve_deb_source.sh`；官方 HTTPS 文件需要原 SHA-256 严格校验及同 URL 归档回退时调用 `Common/download/download_verified_with_wayback.sh`；普通 HTTPS 文件下载调用 `Common/download/download_file.sh`；官方 SHA-256 清单中的最新匹配资产调用 `Common/download/download_latest_checksum_asset.sh`；官方 JSON 元数据直接给出版本和 DEB URL 的来源可调用 `Common/download/download_json_deb_asset.sh`，应用专用 API、字段、域名和包元数据必须作为参数传入；GitHub API 请求调用 `Common/github/github_api.sh`，符合正式 semver Release、`{version}` 资产名模板和 GitHub SHA-256 digest 的资产若需要直接下载，调用 `Common/github/download_latest_stable_release_asset.sh`；Debian / Ubuntu 软件包安装调用 `Common/apt/install_packages.sh`，只下载并解包指定 APT 包调用 `Common/apt/download_and_extract_packages.sh`；linuxdeploy、appimagetool、Type 2 runtime 和已支持的 GTK / Qt 插件调用 `Common/linuxdeploy/prepare_linuxdeploy_tools.sh`，同一 Debian / Ubuntu 环境的 NSS 运行库集合调用 `Common/linuxdeploy/copy_nss_runtime.sh`；第一次空 AppDir 初始化调用 `Common/linuxdeploy/initialize_appdir.sh`。项目脚本的每次下载、安装、解包或初始化只允许保留一条公共入口调用，通用实现全部留在 `Common/`。

## GitHub Actions 中怎么运行

在 GitHub 仓库页面进入 **Actions → Build AppImages → Run workflow**：

- `script_to_build` 选择 `all` 或具体构建脚本。
- `script_search` 可以填写应用名或脚本名称做模糊匹配；填写后优先于下拉选择。
- 标准 AppImage 使用 **Build AppImages**。
- RunImage 使用 **Build RunImages**。
- Termux 工具使用 **Build Termux**。

提交到 `main` 后，应用目录内的变更由 Plan 映射到对应应用；共享构建 action 变更才会选择全部应用。纯仓库级文档修改即使启动 Plan，也不会选择应用构建。AI 提交后默认只核对远端提交、文件和 diff，不持续监控 Actions；需要查看某次运行时再明确提出。

## Release 与版本清单

- 持续更新产物统一发布到 `latest` Release，资产名保持稳定。
- 每个 Build 完成自己的构建和 AppImage 上传后，立即由当前 Build 更新自己的 `software_versions.json` 条目。
- 多个 Build 并发时，只允许版本清单的短读改写临界区使用互斥锁；不得建立等待全部应用的中央 publisher。
- 版本表示软件版本，Release asset digest / SHA-256 表示具体文件内容，两者不能互相替代。
- 构建失败或资产摘要不一致时，不写入新的成功版本记录，也不删除其他应用资产。

## 出现问题时怎么处理

- 构建失败：先读取失败 Job 的完整日志，定位下载、依赖、路径、权限或工具链问题，再一次性修改；不要连续提交多个猜测版本。
- 运行失败：优先保存完整运行日志并结合应用 README、ELF 依赖、AppRun 和已有产物判断；没有证据时不更换整个打包框架。
- 证据不足：明确记录“未确认”，等待新的真实日志、产物或运行反馈；不新增测试 workflow、测试 Job、冒烟脚本或测试代码。
- 暂时无法解决：只在该应用 README 记录现状和不要重复的方向，不要再往根 README 加索引。
- 问题解决：用修复记录替换对应的过时检查条目，同时更新该应用目录内对应的待办状态。

## 提交前人工检查清单

- [ ] 修改范围只包含当前任务需要的文件，没有顺手重构其他应用。
- [ ] 已完整阅读当前应用 README、脚本和 workflow，保留已确认稳定基线。
- [ ] 上游来源、架构、资产名和版本解析均已核实，应用版本没有被 AI 擅自锁定。
- [ ] 构建环境与打包路线一致：quick-sharun 在 Arch，linuxdeploy + appimagetool 在 Ubuntu。
- [ ] Qt 主版本、Qt plugins 和输入法 plugin 一致，没有混用 Qt 5 / Qt 6。
- [ ] AppRun 只有当前应用需要的环境和唯一入口，没有万能模板或无证据 preload。
- [ ] 自定义 AppRun 已完整内联。若独立保存，已核对正文过长的依据、用户授权和应用差异记录。
- [ ] 第一次空 AppDir 初始化只单行调用 `Common/linuxdeploy/initialize_appdir.sh`，没有在应用脚本重复命令。
- [ ] 首次或未确认项目仍保留 `normalize_apprun_paths.sh`；已确认项目已有 Release 解包结果或用户截图作为证据，路径型 export 已原样固化，整理调用已删除，应用 README 已同步。
- [ ] 没有宽泛通配安装、`dist-upgrade`、`chmod 777`、整个 `/usr/lib` 复制或无关系统修改。
- [ ] 最终封装、`version.txt`、稳定资产名和 workflow 发布路径互相一致。
- [ ] 标准应用清单、特例 Job、手动下拉选项、目录和脚本路径没有遗漏或重复。
- [ ] 应用 README 已同步当前实现，并准确区分静态检查、已有构建证据和真实运行反馈。
- [ ] 仓库中没有新增任何测试、冒烟测试、测试 workflow、测试 Job 或测试专用代码。
- [ ] 已检查完整 diff，确认没有无关修改、旧文件、临时产物、凭据或个人环境信息。

## 这份指南怎么维护

这里只维护人工工作顺序、路线导航和长期稳定的仓库级概念。新的强制规则必须写入 `AGENTS.md`；应用特有命令、依赖、兼容处理和故障历史必须写入对应应用 README。应用待办记录在对应应用的 README 或其链接的应用目录内记录中。

不要为了让本指南“更完整”复制整份 `AGENTS.md`，也不要在这里保存旧脚本片段或一次性命令。发生冲突时，以 `AGENTS.md` 和对应应用 README 的当前内容为准。
