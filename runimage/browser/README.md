# Browser RunImage

本目录用于构建包含 Firefox、Microsoft Edge、Google Chrome、Zen Browser、Brave 和 Vivaldi 的浏览器 RunImage 环境。

## 用途与打包方式

- 构建脚本：`setup_browser.sh`。
- 发布产物：`browser`，目标架构为 x86_64。
- 上游基础环境：[VHSgunzo/runimage](https://github.com/VHSgunzo/runimage)；浏览器及依赖通过 Arch 官方仓库和 AUR 安装。
- 技术栈：Firefox / Zen 使用 Gecko，Edge / Chrome / Brave / Vivaldi 使用 Chromium，并配置 GTK/Qt、字体、音频、图形和输入法相关依赖。
- 构建入口：仓库 `.github/workflows/build_runimage.yml` 的 Browser Job，脚本路径为 `runimage/browser/setup_browser.sh`。
- 打包过程：在 GitHub Actions 临时 RunImage 环境中安装软件、写入 `Run.rcfg`，再执行现有瘦身和打包命令；产物继续上传至 `latest` Release，超过分卷阈值时自动分卷发布，合并后的可执行文件名仍为 `browser`。

## 下载与使用

从 [latest Release](https://github.com/newyorkthink/linux-packaging/releases/tag/latest) 下载 Browser RunImage。**同一次下载所需的文件必须全部来自同一个 Release，并放在同一个新建的空目录中；不要混用旧版本分卷。**

- 产物不超过 2,000,000,000 字节时，发布单文件 `browser` 和校验文件 `browser.SHA256SUMS`。
- 产物超过 2,000,000,000 字节时，按 1500 MiB 自动分卷，发布 `browser.part00`、`browser.part01` 等全部分卷，以及 `browser.SHA256SUMS`。分卷数量取决于实际产物大小。
- `browser.SHA256SUMS` 记录当前单文件或全部分卷的 SHA-256 校验值。校验文件最后上传，必须与数据文件来自同一次完整发布。
- 当前 `latest` Release 的分卷文件为：[browser.part00](https://github.com/newyorkthink/linux-packaging/releases/download/latest/browser.part00)、[browser.part01](https://github.com/newyorkthink/linux-packaging/releases/download/latest/browser.part01) 和 [browser.SHA256SUMS](https://github.com/newyorkthink/linux-packaging/releases/download/latest/browser.SHA256SUMS)。通过 Release 页面下载时，必须下载全部分卷及校验文件；如果以后出现 `browser.part02` 等其他分卷，也必须一并下载。
- 每次更新只替换 Browser 自身资产，并清理不再使用的旧单文件或旧分卷，其他 RunImage 的发布方式及附件不变。

### 单文件下载

当 Release 提供 `browser` 时，下载 `browser` 和 `browser.SHA256SUMS` 到同一个新建的空目录。以下路径仅为示例，按实际下载目录替换。

在 Linux 终端执行：

```bash
# 进入存放 browser 和校验文件的目录
cd "$HOME/Downloads/browser-release"

# 校验 Browser RunImage 文件
sha256sum -c browser.SHA256SUMS
```

**确认校验结果显示 `browser: OK` 后，再执行以下命令；校验失败就停止，不要继续。**

```bash
# 赋予 Browser RunImage 执行权限
chmod +x browser
```

```bash
# 启动 Browser RunImage
./browser
```

### 分卷下载与合并

当前 `latest` Release 需要下载 `browser.part00`、`browser.part01` 和 `browser.SHA256SUMS`。通过 [latest Release](https://github.com/newyorkthink/linux-packaging/releases/tag/latest) 下载全部文件，并放入同一个新建的空目录。**如果 Release 页面出现更多 `browser.partXX` 文件，必须全部下载，不能只下载前两卷。**

在 Linux 终端执行：

```bash
# 进入存放全部分卷和校验文件的目录
cd "$HOME/Downloads/browser-release"

# 校验全部 Browser RunImage 分卷
sha256sum -c browser.SHA256SUMS
```

**确认每个分卷都显示 `OK` 后，再执行合并命令；任何一项校验失败就停止，不要继续。**

```bash
# 按分卷编号顺序合并，生成最终文件 browser
cat browser.part[0-9][0-9] > browser
```

```bash
# 赋予合并后的 Browser RunImage 执行权限
chmod +x browser
```

```bash
# 启动合并后的 Browser RunImage
./browser
```

- `sha256sum -c browser.SHA256SUMS` 应对每个分卷显示 `OK`；只要有一项失败或提示 `No such file or directory`，就停止操作，检查是否漏下载文件、文件名是否正确，以及是否在存放文件的目录中执行命令。
- `cat browser.part[0-9][0-9]` 按分卷编号顺序合并当前目录中匹配的全部分卷。当前构建使用两位数字编号；请使用新建的空目录，避免旧分卷混入。
- `browser.partXX` 是数据分卷，不是可独立运行的程序，不需要单独赋予执行权限，也不需要解压。
- 合并后的最终可执行文件名为 `browser`，不添加额外后缀。合并命令会写入当前目录的 `browser` 文件，因此必须在新建的空目录中执行。
- 合并后的文件与原始 Browser RunImage 格式一致，后续使用方式不变。

## Browser RunImage 运行参数说明

### `RIM_NO_NVIDIA_CHECK=1`

禁用 RunImage 的 NVIDIA 驱动版本检查和自动驱动处理流程，避免 browser RunImage 自动检测、匹配、生成或下载 NVIDIA 驱动镜像。

该参数只关闭 RunImage 自己的 NVIDIA 驱动处理机制，不等于禁用 NVIDIA 显卡，也不等于关闭浏览器 GPU 硬件加速；浏览器最终使用哪块 GPU 仍由宿主机图形环境、驱动和浏览器自身设置决定。

### `RIM_SHARE_FONTS=0`

禁用宿主机字体目录共享，默认使用镜像内置字体，减少宿主机字体扫描及字体缓存冲突的风险。保留现有字体软件包及 `RIM_SHARE_THEMES=1`、`RIM_SHARE_ICONS=1`，不改变主题和图标共享设置。

实机排查已确认，浏览器下载列表中 `.AppImage` 文件显示 `File icon` 裂图与字体共享无关（详见下方「已知上游现象」）；关闭宿主机字体共享继续保留，用于避免字体扫描与缓存冲突。

### `RIM_RUN_IN_ONE=1` 和 `RIM_WAIT_RPIDS_EXIT=1`（已注释停用）

`setup_browser.sh` 已注释这两个参数，与 `setup_general_env.sh`、`setup_trading_env.sh` 保持一致，不再主动启用共享容器模式。

实际使用反馈显示，同时启用共享容器及等待相关程序退出的参数后，浏览器仍偶发闪退，因此暂时停用。共享容器下首个终端被中断或关闭也可能影响后续程序；本次闪退的具体根因尚未确认，不能保证停用后所有闪退都消失。

脚本以追加方式写入 `Run.rcfg`，注释这两行不会移除旧镜像或已有配置中的对应设置；已有产物不会因仓库脚本修改而自动改变。

## Browser RunImage 软件包说明规则

`setup_browser.sh` 新增任何软件包时，都应在安装命令下方补充一行中文说明，注明新增原因和用途，避免以后无法判断某个依赖是否仍然需要。

当前额外加入 `libsecret`，用于为 Chromium 系浏览器提供 Secret Service 客户端库，使 Edge、Chrome、Brave、Vivaldi 等能够访问 KeePassXC、GNOME Keyring 等密码与凭据存储后端。

新增 `noto-fonts-cjk`，为镜像提供简体中文、繁体中文、日文和韩文字体，避免关闭宿主机字体共享后网页字符缺失或显示异常。保留现有字体软件包。

## 已知上游现象（保持现状）

### Microsoft Edge 下载列表 `.AppImage` 显示 `File icon` 裂图

- **现象**：在 Linux 实机环境的 Microsoft Edge 下载列表中，`.jpeg` 等普通文件图标正常显示，仅 `.AppImage` 文件显示 `File icon` 裂图。
- **已排除因素**：
  1. **非字体共享问题**：`RIM_SHARE_FONTS=0` 生效后复测，`.AppImage` 依然显示 `File icon`。
  2. **非 MIME 识别缺失**：核对容器内 `/usr/share/mime/globs2`，已正常包含 `60:application/vnd.appimage:*.appimage` 与 `50:application/x-iso9660-appimage:*.appimage`。
  3. **非图标共享遮挡或镜像缺可执行文件图标**：使用 `RIM_SHARE_ICONS=0` 隔离宿主机 `/usr/share/icons` 后，确认容器内置 `Adwaita` 主题已包含 `application-x-executable-symbolic.svg`、`scalable/mimetypes/application-x-executable.svg` 与 `16x16/mimetypes/application-x-executable.png`；彻底结束后台 Edge 进程并以 `RIM_SHARE_ICONS=0` 全新启动复测后，`.AppImage` 仍显示 `File icon`，`.jpeg` 正常。
- **当前结论**：属于 Microsoft Edge / Chromium 在 Linux 下对 `application/vnd.appimage` 类型的 `fileicon` 显示瑕疵，与 Browser RunImage 打包、字体或图标共享无关；不影响下载与正常使用，默认保持现状，不在打包层作额外干预或重编镜像。

## 修复记录

### 2026-12-08：补充 Browser 内置 CJK 字体

- 故障现象：关闭宿主机字体共享后，浏览器网页中的部分韩文字符显示异常。
- 修改文件：`setup_browser.sh`、`README.md`。
- 处理内容：在现有软件包列表中增加 `noto-fonts-cjk`，补齐中日韩字体支持，保持 `RIM_SHARE_FONTS=0` 及其他配置不变。
- 验证状态：用户提供的 YouTube 页面截图显示韩文标题及网页文字正常显示，视频播放和页面滚动正常。

### 2026-12-08：关闭 Browser 宿主机字体共享

- 故障现象：浏览器下载列表中的部分文件图标显示异常，具体根因尚未确认。
- 修改文件：`setup_browser.sh`、`README.md`。
- 处理内容：将 `RIM_SHARE_FONTS=1` 改为 `RIM_SHARE_FONTS=0`，保留内置字体、主题和图标共享及其他构建配置。
- 验证状态：静态核对配置、脚本差异及文件权限；构建和实际运行效果未验证。

### 2026-09-13：停用 Browser 共享容器参数

- 故障现象：同时启用 `RIM_RUN_IN_ONE=1` 和 `RIM_WAIT_RPIDS_EXIT=1` 后，实际使用仍有浏览器偶发闪退反馈。
- 根因状态：尚未确认具体崩溃原因，本次按反馈暂时停用共享容器模式。
- 修改文件：`setup_browser.sh`、`README.md`。
- 处理内容：注释两条参数写入命令，补充停用原因，与 general_env、trading_env 的不启用策略保持一致；其他配置与打包命令不变。
- 验证状态：完成脚本语法和完整差异静态检查；未监控 Actions，构建及运行结果未验证。

## 变更记录

### 2026-12-08：Browser RunImage 支持自动分卷发布

- 构建产物超过 GitHub Release 单文件大小限制时，自动按 1500 MiB 分卷，并发布独立的 `browser.SHA256SUMS` 校验文件。
- 保留全部浏览器及内置 CJK 字体，构建脚本、运行参数及其他 RunImage 的发布方式不变。
- 验证状态：GitHub Actions 的 Browser 构建与发布 Job 成功，latest Release 已生成分卷和 SHA-256 校验文件；用户提供的浏览器页面截图显示网页正常运行。截图未包含校验命令的完整输出。

### 2026-09-13：浏览器环境迁入独立目录

- 将 `runimage/setup_browser.sh` 原样迁移到 `runimage/browser/setup_browser.sh`，保留脚本内容、可执行权限和共享容器参数的注释状态。
- 将 Browser 运行参数、软件包说明和既有修复记录迁入本 README；上级 README 保留入口及其他环境说明。
- 同步更新 workflow 的 push 路径、手动选项、计划映射和 Browser Job 脚本路径；构建产物名仍为 `browser`。
- 验证状态：核对迁移前后脚本 Git blob SHA、路径映射和完整差异；未监控 Actions，构建及运行结果未验证。
