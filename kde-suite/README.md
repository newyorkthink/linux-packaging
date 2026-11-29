# KDE Suite

`kde-suite/build_kde_suite.sh` 构建一个共享挂载的 `kde-suite.AppImage`，内含 KDE Connect、Dolphin、KFind、Konsole、Filelight、KDF、Okular、Gwenview、Haruna、Ark、Kompare、Qt6ct、Plasma Activities 后台及必要的 KDE/KF6 运行组件。

## 当前稳定基线（2026-10-23）

当前功能源码基准为 [`4ac2418d271e4935055f4f662122873ff10c9ae6`](https://github.com/newyorkthink/linux-packaging/commit/4ac2418d271e4935055f4f662122873ff10c9ae6)（`修复 Haruna 中文菜单与快捷键重叠`），包含 KIO worker 入口、KDE 图标引擎与 Kirigami Forms 依赖，以及 Haruna 专用控件样式修复。该提交的 [KDE Suite 构建与发布](https://github.com/newyorkthink/linux-packaging/actions/runs/39698105440/job/119560408839)已成功完成；实机验收范围仍以下述反馈及原修复记录为准。

前一功能源码基准为 [`3d07d518c607479658392ce23017ea7d4d36ea3e`](https://github.com/newyorkthink/linux-packaging/commit/3d07d518c607479658392ce23017ea7d4d36ea3e)（`补齐 KDE 图标引擎和 Kirigami Forms 运行依赖`），包含前一次 KIO worker 入口修复。两次修复已依据 Linux 实机反馈和截图确认以下结果：

- **KIO worker 入口修复：** [`c8fb937d49de04e8e63b48a877b3d9e4cc215164`](https://github.com/newyorkthink/linux-packaging/commit/c8fb937d49de04e8e63b48a877b3d9e4cc215164)（`修复 KDE Suite KIO worker 启动路径`）恢复了 Dolphin 文件夹内容预览；KDE Connect 手机存储目录也已能够正常列出。
- **图标引擎与 Kirigami Forms 依赖修复：** `3d07d518c607479658392ce23017ea7d4d36ea3e` 修复后，Dolphin 左侧单色图标恢复，KDE Connect 图形界面能够正常打开并显示设备已连接。

两次修复均位于 `deploy_suite_apps.sh`，对应中文注释已经说明缺失依赖和 worker 绕过 sharun 的原因。worker 的改名与相对链接、图标引擎及 Cards/Flat/Templates 的显式依赖收集、对应完整性检查和执行顺序均作为稳定基线原样保留。后续处理配色问题时，不得无证据回退或改写这些已验证内容；纯文档提交不替代上述功能源码基准。

下文详细修复记录中的故障现象、原因、修复过程和云端检查证据继续保留；对应过时待验证表述已按最新用户实测结果更新。

### 2026-10-23：用户实机验收通过

根据用户明确反馈及 Linux 实机截图，以下五项均已确认正常，按“用户实测通过、已完成”记录：

- **Haruna 中文菜单与快捷键：** 菜单动作名称与右侧快捷键分开显示，不再重叠。
- **KDE Connect 图形界面：** 能够正常打开，并显示设备已连接。
- **KDE Connect 手机目录浏览：** 能够通过内置 Dolphin 正常列出手机存储目录。
- **Dolphin 文件夹内容预览：** 文件夹图标上能够显示目录内文件的缩略图拼贴。此处指文件夹图标中的内容预览，与单个 AppImage 的内置图标预览、右侧信息面板的视频播放分别记录。
- **Dolphin 侧栏单色图标：** 左侧“主文件夹”“桌面”“下载”等位置的小图标正常显示，深色界面下不再变黑而难以辨认；此项与“文件夹”树隔行底色异常分别记录。

上述五项作为当前稳定基线保留，后续 AI 不得因没有重复测试而重新标为待验证或要求再次验收。此次确认不扩大为文件共享属性页、空白任务进度框或整套应用均已重新验收。

### 2026-10-23：文件选择窗口显示验收通过

- **用户实测通过、已完成：** 用户提供的 Okular 实机截图显示，“打开文档”的文件选择窗口选中行文字清楚，“最近文档”列表显示正常；用户明确确认当前显示正常。本项不再列为当前待修或待验收事项，不要求重复测试。
- **历史记录：** 旧记录曾描述 Qt 内置文件选择器在个别浅色配色下，选中目录的文字和背景对比度偏低。该描述仅保留为历史，不据此把当前正常显示重新列为问题。
- **处理范围：** 本次仅更新验收状态，没有新增程序修复；现有 Qt 内置文件选择器和防闪退实现保持原样，不恢复 `qgtk3`/`qxdgdesktopportal` 后端。

### 2026-10-23：当前保留的三项问题

原 2026-10-23 记录包含四项问题；其中“DwarFS AppImage 显示通用图标”已于 2026-11-29 移出保留问题清单（随上游 `quick-sharun` 默认开启 SquashFS 元数据 sidecar 与本仓库 `.DirIcon` 压缩机制解决，详见 [DwarFS 缩略图记录](./docs/dwarfs-appimage-thumbnail-reference.md) 及下文检查记录）。当前继续保留的是以下三项，不等于已经修复；此前已决定保留的 Portal、虚拟显示器、Markdown 字重和非致命日志等事项维持原记录，不与本轮三项合并计数。

| 事项 | 出现位置与现象 | 当前处理决定 |
| --- | --- | --- |
| Dolphin 深色启动时文件夹树出现灰黑条纹 | Dolphin 左侧“文件夹”树中，各行底色明显灰黑相间；这是树视图的背景问题，与已恢复的侧栏单色图标分别记录。 | 已有上游同类问题记录，等待上游修复；不恢复已撤回的配色插件或启动注入。详见下节及 [配色方案参考](./docs/dolphin-palette-reference.md)。 |
| Dolphin 信息面板部分视频有声音但黑屏 | Dolphin 右侧“信息”面板内的视频预览，部分视频播放时有声音但全程黑屏；与 Haruna 播放窗口分别记录。 | 尚未修复、根因未确定，不能断定属于上游或打包问题；本轮保留现状，不重复已无效的禁用硬件解码等方向，不加入补丁或启动干预。详见 [视频预览黑屏记录](./docs/dolphin-video-preview-black-screen-reference.md)。 |
| Dolphin“属性 → 共享”提示服务不可用 | 在 Dolphin 中右键文件夹，打开“属性 → 共享”页面时提示“文件共享服务不可用”；这里是把本机文件夹通过 Samba/SMB 共享给其他设备的设置，与 KDE Connect 手机目录浏览分别记录。 | 当前共享页依赖宿主 Samba 服务；本轮不在 AppImage 内置并启动 Samba 服务器。需要使用该页发布 SMB 文件夹共享时，应在主机配置并启用服务。 |

上述三项不作为要求用户重复验收已完成五项功能的理由。已有失败尝试和撤回方案继续保留历史；没有新的有效证据及针对该事项的明确修改授权时，不自动重试。

### 仅保留历史：空白 KDE/KIO 任务进度窗口

旧截图曾显示一个来源和目标均为空的独立任务进度窗口，但原记录未保存触发操作，没有已确认的菜单入口或复现步骤，也没有确认该现象在当前成品中仍然存在。此项仅保留历史现象，不计入本轮四项，不标为已修复，不再列为当前待解决或待验收事项，不要求用户寻找窗口或重复测试。

### 保留现状：Dolphin 启动时的深色配色异常

实机反馈显示，直接以深色主题启动 Dolphin 时，左侧“文件夹”树的隔行底色呈明显灰黑相间；浅色主题下不明显，先切换到浅色再切回深色后恢复正常。该启动状态与切换后的显示不一致，按下述已知上游问题保留，与已恢复的单色图标分别记录。是否与下文旧记录中的“重启后的配色异常”完全同源尚未确认，不重复已实机无效并回退的启动注入方案。

2026-10-22 处理决定：上游 [Bug 514786](https://bugs.kde.org/show_bug.cgi?id=514786) 已记录“启动出现异常条纹，切换配色后恢复”的同类问题，并归入 [Bug 467752](https://bugs.kde.org/show_bug.cgi?id=467752)。此项按已知上游问题保留，等待上游修复；除非用户知晓归属后仍明确强调要求本仓库修复，否则不增加本地规避实现。

上游 Bug 应留给上游维护者修复，本仓库默认保留上游原有实现及该 Bug。自行修改源码、打补丁或增加插件、注入等干预后，本地改动可能在上游正式修复后继续生效，与官方修复重复干预同一逻辑、覆盖官方行为，或因新版实现变化而不再兼容，进而引入新问题并增加升级和排查成本。因此，除非用户知晓上游归属及上述原因后仍明确强调要求修复，并批准具体修改清单，否则不得将这类本地修复接入或保留在正式构建、启动和发布链中。

首次绘制前同步配色缓存的插件方案已按用户要求撤回，当前构建、启动和版本指纹均不包含该插件。技术证据、原始实现及验证边界保存在 [Dolphin 配色方案参考](./docs/dolphin-palette-reference.md)，仅供后续 AI 研究，不作为启用指令。文件夹预览、手机目录、单色图标、KDE Connect 图形界面和 Haruna 菜单的既有修复保持原样。

## 稳定基线（2026.08.08）

当前版本按“核心功能可重复使用、已知日志不影响结果”验收，不以终端完全无输出作为稳定标准。已完成的实际验收包括：

- KDE Connect 可打开“共享文件”内置选择器，不再闪退；选择小文件后手机可完整收到。
- Dolphin“下载服务”可正常加载和显示项目，不再白屏；是否安装第三方服务由用户自行决定。
- Okular 可打开 PDF 和 Markdown，点击“打开文档”不再闪退。
- Haruna 可播放本地视频及 yt-dlp 支持的网络链接，网络视频可持续播放且不再因 yt-dlp 子进程处理错误卡住。
- Dolphin、Ark、Gwenview、Kompare、Konsole、Filelight、Activities、KIO 和 SSHFS 的关键入口均有构建期完整性检查。
- Qt6ct、KFind、KDF 已加入同一个 AppImage 和图形启动器；已确认 Qt6ct 设置界面能够正常打开。
- Qt6ct AppImage 配色路径持久化修复已完成实机验收：内置配色不再依赖失效的 `/tmp/.mount_*` 绝对路径，而是迁移到当前用户固定配置目录；修复不写死明暗主题，也不写死用户名。
- 图形启动器保持三列布局，所有应用卡片固定为 `180×150`，不再因最后一列文字宽度而横向拉伸。

这里的“稳定”不表示所有桌面会话、Portal、硬件解码器、视频编码和第三方下载源都没有上游警告；下文列出的边界仍然存在。

### 基准提交与回退规则

- 当前仓库迁移基准为 [`f4b0ace822ac90774c010b078f61d19afe5fb799`](https://github.com/newyorkthink/linux-packaging/commit/f4b0ace822ac90774c010b078f61d19afe5fb799)（`Migrate KDE Suite AppImage files`）。该提交把旧仓库 `wx-projects/appimage-builds/kde/` 的 12 个文件原样迁移到当前仓库 `kde-suite/`；它用于确认迁移内容完整，不代表重新进行了一次功能实机验收。
- 当前仓库工作流接入基准为 [`0df09c6494fc38bc45e85d3772f44fad2fd57cc1`](https://github.com/newyorkthink/linux-packaging/commit/0df09c6494fc38bc45e85d3772f44fad2fd57cc1)（`Integrate KDE Suite AppImage build [skip ci]`）。该提交将仓库路径统一为 `kde-suite/...`，并把 KDE Suite 接入当前 `.github/workflows/build.yml` 的独立 `build_kde_suite` job；它属于迁移适配，不替代下列迁移前已完成实机验收的功能基准。
- 迁移前最后一个已完成实机验收的功能源码基准为旧仓库 [`4c29370ffa2be58c65d0a9e00e63d2cff2ef58df`](https://github.com/wx-projects/appimage-builds/commit/4c29370ffa2be58c65d0a9e00e63d2cff2ef58df)（`修复 Qt6ct AppImage 配色路径持久化`）。该提交只在 `deploy_utility_apps.sh` 中增加独立 `01-kde-suite-qt6ct-color-path.hook` 及对应构建期检查，不修改已经验证有效的 Dolphin、Haruna、KDE Connect、KIO、MIME、图标主题和启动器运行逻辑；当时产物已完成实机验收，Qt6ct 配色路径持久化修复确认有效。
- 迁移前上一个 2026.08.08 功能稳定基准为旧仓库 [`0053f35d8c702fffe82ecd3b57a41a0196cc1a4f`](https://github.com/wx-projects/appimage-builds/commit/0053f35d8c702fffe82ecd3b57a41a0196cc1a4f)（`Fix KDE Suite launcher card sizes`），保留为 Qt6ct 配色持久化修复之前的历史回退点。
- 迁移前早期完整构建记录为旧仓库 [`447519e4196b4ff29434467dff7f4611eee051f5`](https://github.com/wx-projects/appimage-builds/commit/447519e4196b4ff29434467dff7f4611eee051f5)（`补充 KDE Suite 轻量工具说明`）。旧仓库 GitHub Actions Run `31241444761` 的 `build_kde` 已成功完成，并确认 Qt6ct、KFind、KDF 已进入套件；该记录只用于保留迁移前完整构建历史，不替代当前仓库的迁移基准或迁移前最后功能基准。
- 更早的迁移前功能稳定基准为旧仓库 [`2c33b838639f46cd9c92202d46352e20fc137b97`](https://github.com/wx-projects/appimage-builds/commit/2c33b838639f46cd9c92202d46352e20fc137b97)（`Finalize KDE Suite stable build checks`），继续作为 2026.07.31 版本的历史回退点。
- 后续功能修改必须建立在最近一次稳定基准之上。若新增改动出现构建失败、功能回退或实机异常，应撤销该基准之后尚未验证的功能改动，回到最近一次已验证的基准，不在错误方案上连续叠加修补。
- 稳定基准可以继续向前推进。新增功能完成后，只有在构建检查通过、现有功能未受影响且新增功能完成实机验收时，才把对应提交登记为新的当前稳定基准；原有基准继续保留为历史回退点。
- 每次形成新的稳定基准，都必须在本节记录日期、完整提交哈希、提交说明和实际验收结果。纯文档提交不替代功能源码基准。

## 启动入口

- `kde-suite`：打开 KDE Suite 图形启动器。
- `kdeconnect`：直接打开 KDE Connect。
- `dolphin`：直接打开 Dolphin。
- `kfind`：直接打开 KFind，查找文件和文件夹。
- `konsole`：直接打开 Konsole。
- `filelight`：直接打开 Filelight。
- `kdf`：直接打开 KDF，查看磁盘、挂载点和剩余空间。
- `okular`：直接打开 Okular，处理 PDF 和其他受支持文档。
- `gwenview`：直接打开 Gwenview，查看图片。
- `haruna`：直接打开 Haruna，播放视频和音频。
- `ark`：直接打开 Ark，管理压缩包。
- `kompare`：直接打开 Kompare，比较文本文件和文件夹差异。
- `qt6ct`：直接打开 Qt6ct，管理 Qt6 外观、字体和图标主题。

这些入口均指向同一个 AppImage。由启动器从当前 `$APPDIR/bin` 启动的内部程序共用同一个 FUSE 挂载。

## 已完成的集成

- 固定使用简体中文界面，并保留宿主区域格式。
- 打包 Fcitx5 Qt6 输入模块，Konsole 等 Qt6 应用可使用宿主 Fcitx5 输入中文。
- 图片默认使用 Gwenview，视频和音频默认使用 Haruna，PDF 默认使用 Okular。
- Haruna 内置 Arch 仓库版 `yt-dlp`、匹配的 `yt-dlp-ejs` 和 Deno，可解析 YouTube 等 yt-dlp 支持的网站链接；本地播放链路保持不变。
- Haruna 通过专用启动入口使用上游默认的 `org.kde.desktop` Qt Quick 控件样式，为中文菜单动作与快捷键分别安排宽度；播放程序本体、yt-dlp 链路、快捷键绑定和用户配色配置保持原样，已通过实机验收。Filelight 同样采用专用入口选择 `org.kde.desktop`，用于处理首页菜单文字与快捷键重叠，该菜单布局修复已通过用户实机验证；其余应用继续使用现有 `org.kde.breeze`。
- Dolphin 可显示受支持 AppImage 的内置图标和元数据。
- KDE Connect 图形入口会复用现有 `kdeconnectd`；不存在时才启动 AppImage 内后台。
- Dolphin 会复用现有 `org.kde.ActivityManager`；不存在时由 AppImage 启动 `kactivitymanagerd`，不需要 `sudo`。
- Kompare 已接入 Dolphin 的“比较文件”，选择两个文本文件或两个文件夹时可用。
- Qt6ct、KFind 和 KDF 作为轻量实用工具进入同一个 AppImage；Qt6ct 继续使用用户级 `~/.config/qt6ct/qt6ct.conf`，不会修改宿主 `/usr`，KFind 与 KDF 也以普通用户权限运行。
- Qt6ct 只保存字体名称等 Qt6 外观配置；当前 AppImage 不额外内置 Cantarell 等字体文件，实际字体由宿主 Fontconfig/字体库解析和回退。
- Qt6ct 从 AppImage 内选择配色时可能把当前 FUSE 挂载目录保存到 `color_scheme_path`。运行时 Hook 只在该路径属于旧 `/tmp/.mount_*/share/qt6ct/colors/*.conf` 时，将当前 AppImage 内同名配色复制到 `${XDG_CONFIG_HOME:-$HOME/.config}/qt6ct/colors/` 并改写为固定用户路径；不写死配色名称，因此浅色、深色和其他内置配色均保留用户最后选择，已经使用固定路径或用户自定义外部配色时不改。
- 图形启动器的应用卡片固定为 `180×150`；卡片不再使用 `QSizePolicy::Expanding`，三列宽度保持一致。
- Dolphin 的“下载服务”等 KDE NewStuff/Kirigami 窗口已包含 `qqc2-breeze-style`；运行时会清除优先级更高、但会被误当成 QML 模块的 `QT_STYLE_OVERRIDE=Breeze`，再固定使用 `org.kde.breeze`。同一修复也保证 Haruna 能加载主界面。
- KIO 已打包 `kiod6` 主进程、`kioexecd`、`kpasswdserver`、`kssld` 三个按需插件，以及 `org.kde.kiod6`、`org.kde.kioexecd6`、`org.kde.kpasswdserver6`、`org.kde.kssld6` 四个 D-Bus activation 文件。
- SSHFS 与 `libfuse3` 保留在 AppImage 内；`fusermount3` 必须使用宿主系统安装的特权 helper，不能复制进 AppImage。宿主需要安装 `fuse3` 并提供可执行的 `/usr/bin/fusermount3`。
- Qt6ct 仍负责配色和外观，但不打包 `libqgtk3.so` 与 `libqxdgdesktopportal.so` 文件对话框后端；Okular 和 KDE Connect 统一使用 Qt 内置选择器，避免连接宿主原生后端时崩溃。
- Ark、回收站、缩略图、文件预览、终端和磁盘空间分析组件均已集成。

## 明确不打包的组件

- 不加入 `org.kde.kuiserver`。它由 Plasma 工作区提供，只负责在 Plasma 中统一显示后台任务进度；KIO 实际复制、下载服务和 KDE Connect 文件传输不依赖它。为一条日志引入完整 `plasma-workspace` 会扩大体积和运行时耦合。
- 不加入 Kate/KWrite。当前套件定位为设备连接、文件管理、文档查看、图片和媒体处理，简单文本编辑可使用宿主编辑器。Kate 本身是稳定的 KDE 应用，若以后明确加入，会随 Arch 软件包在每次 AppImage 重建时更新，不需要像大型 IDE 那样单独维护更新器；但它不是当前稳定目标的依赖。
- 不在 AppImage 内启动完整桌面 Portal broker。`xdg-desktop-portal-kde` 后端已经随依赖进入构建环境，但 `org.freedesktop.portal.Desktop` 服务属于宿主桌面会话；没有该服务时，Input Capture 等 Portal 功能不能仅靠继续复制动态库解决。
- 不预装 Dolphin“下载服务”中的第三方项目。该窗口能够查询和展示内容即表示本地 KNewStuff 链路正常，第三方服务的安全性、兼容性和可用性不属于本仓库保证范围。

## 后续可选扩展

以下两项仅作为后续评估记录，当前稳定版均未实现，也不表示已经计划加入。没有明确使用需求时继续保持现有稳定基线，后续有时间再分别评估。

- **KRunner**：可在 i3 下提供搜索、程序启动、计算和命令入口。Arch 的 `krunner` 软件包本身只是框架库，真正的 `/usr/bin/krunner` 和核心搜索插件属于 `plasma-workspace`；若以后加入，应只选择性部署所需程序、插件、QML 和数据文件，不打包完整 Plasma 工作区。
- **Plasma Browser Integration**：技术上可以将 `plasma-browser-integration-host` 及其运行依赖打包进 KDE Suite，用于浏览器 MPRIS 媒体控制和通过 KDE Connect 发送网页链接。但浏览器扩展及 `NativeMessagingHosts` 配置仍需安装在宿主浏览器环境中；浏览器标签页和历史搜索还需要 KRunner，i3 会话下也不提供完整的 Plasma 下载通知，并可能产生一个由浏览器宿主进程保持的额外 AppImage 挂载。只有在明确需要这些功能并完成对应浏览器兼容性检查后再考虑加入。

## 图标主题

KDE Suite 统一使用标准 `breeze` 和 `breeze-dark` 图标，不再打包完整 Flat Remix 图标集。

若宿主 Qt6ct 仍设置为 `Flat-Remix-Blue-Dark`，AppImage 内提供同名兼容入口并直接继承 `breeze`。这样既不会出现主题不存在警告，也不会混用 Flat Remix 的文件夹、工具栏和状态图标；宿主系统中的其他程序不受影响。

## 构建结构

- `build_kde_suite.sh`：构建入口，预装额外应用、Activities、Breeze QML 样式、yt-dlp 和 Deno，再加载套件级部署。
- `build_core.sh`：已验证的 KDE Suite 基础构建逻辑。
- `deploy_utility_apps.sh`：部署 Qt6ct、KFind、KDF、Qt6ct 配色路径迁移 Hook 及其桌面入口、运行数据和 Hicolor 应用图标。
- `deploy_suite_apps.sh`：最终部署入口，按顺序组合 Haruna、Python 版 yt-dlp、yt-dlp-ejs、Deno、Activities、现有应用集成、MIME、语言和主题检查。
- `deploy_activities.sh`：部署 `kactivitymanagerd`、活动插件、Qt SQLite 驱动、D-Bus 描述和 Dolphin 启动包装。
- `deploy_icon_theme.sh`：保留 Breeze/Breeze Dark，并创建 `Flat-Remix-Blue-Dark` 到 Breeze 的兼容入口。
- `deploy_app_integration.sh`：应用集成脚本，负责 Okular、Ark、Gwenview、Kompare、文件关联、KDE Connect 后台、Qt6ct 运行环境、中文翻译和 Fcitx5；由原 `okular_ark.sh` 原样重命名，文件内容及调用顺序保持不变。
- `config/apps.ini`：图形启动器的应用清单和中英文名称，构建时复制为包内 `share/kde-suite/apps.ini`。
- `src/kde_suite_launcher.cpp`：Qt6 Widgets 启动器源码，由基础构建脚本编译；运行时继续读取包内应用清单。
- `resources/`：套件静态资源，保存 `org.kde.kdesuite.desktop` 与 `kde-suite.svg`。构建脚本从这里读取，成品内仍使用既有 desktop 和图标位置。

## 已知限制与非致命日志

- Dolphin“属性 → 共享”页面由 `kdenetwork-filesharing` 提供，但实际 Samba `smbd` 服务属于宿主系统，不在 AppImage 内启动。宿主未安装或未启用 Samba 时会显示“文件共享服务不可用”；如果不使用 Samba 文件夹共享功能可直接忽略，不影响 Dolphin 普通文件管理、KDE Connect 及套件其他功能。
- i3/Kali 会话没有运行 `org.freedesktop.portal.Desktop` 时，终端可能出现 `qt.qpa.theme.gnome ... ServiceUnknown` 或 KDE Connect Input Capture 错误。文件共享、设备连接和播放正常时可忽略；不要仅为消除日志给 AppImage 增加权限或强行启动桌面服务。
- KDE Connect 可能输出 QML `depends on non-bindable properties`、Breeze `Value is null`、通知扩展未实现或蓝牙 `Missing CAP_NET_ADMIN`。文件已完整送达、设备连接和多媒体控制正常时，这些是上游界面或可选能力日志。
- AppImage 缩略图插件主要通过 `libappimage` 读取 SquashFS 元数据。自 2026-11-28 上游 `quick-sharun` 默认开启 128 KiB SquashFS 元数据 sidecar（配合本仓库 `.DirIcon` 按需压缩入口）后，新版 DwarFS AppImage 已可在 Dolphin 正常显示应用图标；仅尚未带 sidecar 重建的旧包或未附带 sidecar 的第三方纯 DwarFS 包仍会显示通用图标并输出 `This doesn't look like a squashfs image`，不影响执行，详情见 [DwarFS 图标记录](./docs/dwarfs-appimage-thumbnail-reference.md)。
- Dolphin 信息面板使用 Qt Multimedia/FFmpeg 预览，与 Haruna 的播放链路不同。个别视频可能只有声音、画面为黑色，或输出 VDPAU/PipeWire/AAC 时间戳提示；同一文件在 Haruna 中画面和声音正常时属于预览后端或编码差异。
- Okular 打开 Markdown 时会按 Markdown 标题层级使用不同字重，缺少完全匹配的中文字体时还可能回退到另一字重；内容和 PDF 输出正常时属于排版差异。
- Haruna 设置页可能输出 QML `width/null`、`Binding loop` 或 `not placed in the graphics scene` 警告；设置页面和播放功能正常时属于上游界面日志。
- Dolphin“下载服务”可能输出 Kirigami `Could not create delegate`、`Object or context destroyed during incubation` 或短暂的 `QSslSocket device not open`；列表已正常加载且窗口可操作时不影响功能。
- KDE Connect Indicator 偶尔输出 `QSystemTrayIcon::setVisible: No Icon set`；托盘图标和菜单随后正常出现时可忽略。
- Kompare 使用文本 `diff`，不提供 PDF 版面或内容语义比较；PDF 应使用专用 PDF 比较工具。
- 主动关闭 AppImage 时，仍在运行的子程序可能产生 FUSE 挂载 busy 或 `QProcess ... still running`；若播放一直停在加载状态并连续出现该日志，则不属于可忽略情况。

## 已踩过的坑

- 不直接复制 PyInstaller 版 yt-dlp 可执行文件。当前使用 Arch Python 版 `yt-dlp`、匹配的 `yt-dlp-ejs`、内置 Python 和 Deno，并在打包前实际执行版本及模块导入检查。
- `QT_STYLE_OVERRIDE=Breeze` 是 Widgets 风格名，不是 Qt Quick Controls 模块名。让它进入 Haruna/Kirigami 会导致 `module "Breeze" is not installed`、Haruna 无法启动或下载服务白屏；运行时必须清除它并使用 `org.kde.breeze`。
- Qt6ct 将 AppImage 内颜色方案保存为 `/tmp/.mount_*/share/qt6ct/colors/*.conf` 的绝对路径时，旧挂载在 AppImage 退出或系统重启后会消失，下一次启动就可能回退为默认浅色。不能写死某个深色配色；最终按配色文件名把当前用户最后选择迁移到固定用户配置目录，换用户、换电脑和明暗切换均使用各自 `$HOME`/`XDG_CONFIG_HOME`。
- 曾尝试只为 Dolphin 构建 C++/CMake 启动注入库，由 Dolphin 启动包装脚本通过 `LD_PRELOAD` 加载，校验进程名并从继承环境移除自身，再使用两次零延时 `QTimer::singleShot(0, ...)`，在 qt6ct 初始化后调用 `KColorSchemeManager::activateScheme()` 重新应用 `[UiSettings] ColorScheme`。初版因 `find_package(KF6 REQUIRED COMPONENTS ColorScheme)` 找不到 `KF6Config.cmake` 而构建失败；改为 `find_package(KF6ColorScheme REQUIRED)` 后构建通过，但实机测试对重启后的配色异常没有效果，因此相关源码、构建步骤和注入逻辑均已回退，稳定版不保留该方案。
- 宿主 Qt6ct 的 `standard_dialogs=gtk3/xdgdesktopportal` 会把 AppImage 文件选择交给不便携后端，曾导致 KDE Connect“共享文件”和 Okular“打开文档”闪退；最终只保留 Qt 内置选择器。
- `fusermount3` 是宿主上带特权属性的 helper。复制到 AppImage 后权限丢失且会遮蔽 `/usr/bin/fusermount3`，导致 SSHFS `Operation not permitted`；因此只打包 `sshfs` 和 `libfuse3`。
- 四个 KIO D-Bus 名称不是四个独立守护进程；它们共用 `kiod6`，另外三个功能由插件按需加载。仅复制程序或仅复制 `.service` 都不完整。
- KDE Connect 图形程序在当前 Qt/KDE 组合下使用 QML 磁盘缓存会在部分设备操作中崩溃；只对 `kdeconnect-app` 禁用缓存，避免影响其他 QML 应用。
- SquashFS 与纯 DwarFS AppImage 原先不能由同一个现有缩略图插件完整覆盖。套件保留普通 SquashFS AppImage 的图标/元数据能力；该问题随后已通过上游 `quick-sharun` 默认嵌入 128 KiB SquashFS 元数据 sidecar 解决（详见 [DwarFS 图标记录](./docs/dwarfs-appimage-thumbnail-reference.md)）。

## 检查记录

### 2026-09-12：Dolphin 部分 AppImage 图标预览

本条检查记录已于 2026-11-17 原样迁入 [DwarFS 图标记录](./docs/dwarfs-appimage-thumbnail-reference.md)，与该问题的其他历史和当前结论集中保存。

### 2026-10-21：修复 KIO worker 绕过 sharun 的启动路径

- **故障证据：** 用户启动日志中，文件夹预览已经启用，`shared/bin/kioworker` 却反复报 `libKF6KIOCore.so.6: cannot open shared object file`。核对当日 Release 成品后确认该库已在 `AppDir/lib`，原始 worker 直接运行可复现缺库错误，原有 `AppDir/bin/kioworker` 经 sharun 启动则能进入程序。
- **原因：** KIO 6.31.0 通过 `KLibexec::kdeFrameworksPaths()` 优先搜索 `QCoreApplication::applicationDirPath()`；Dolphin 的真实程序位于 `shared/bin`，因而选中同目录的原始 worker ELF，绕过 sharun 提供的包内动态加载器和库搜索路径。仅调整 `PATH` 无法改变这个优先顺序。
- **修复：** 在全部依赖部署完成、最终压缩前，将原始 worker 和对应 sharun 启动器分别改名为 `shared/bin/kde-suite-kioworker`、`bin/kde-suite-kioworker`；`shared/bin/kioworker` 和 `bin/kioworker` 均使用相对链接指向该启动器。原程序内容、库文件和现有运行时 Hook 保留。
- **云端检查：** 在 Release 解包目录验证两个入口，有无继承 `SHARUN_DIR` 时均能进入 worker，不再报动态库缺失；使用成品内 Qt 6.12.0 与 KCoreAddons 的搜索函数，确认 KIO 首选路径解析到 sharun 启动器，并可由 Qt 子进程启动。修后入口也能加载 `thumbnail.so`；这些检查未提交临时测试文件。
- **验证边界：** 上述云端结果确认子进程的路径选择与启动、插件加载。完整 AppImage 构建已成功；用户已实机确认 Dolphin 文件夹拼贴预览和 KDE Connect 手机目录浏览恢复，该修复已纳入稳定基线。空白任务进度框按上文“仅保留历史”记录，不再作为当前待验收事项。

### 2026-10-21：补齐 KDE 图标引擎与 Kirigami Forms 运行依赖

- **保留已验证结果：** 提交 `c8fb937d49de04e8e63b48a877b3d9e4cc215164` 的 worker 入口修复已由用户实机确认文件夹内容预览恢复；后续截图也显示 `kdeconnect://` 手机内存目录能够正常列出。此次保留该入口布局。
- **故障证据：** 当前成品左侧单色图标变黑，KDE Connect 图形界面和 Dolphin 文件共享页面报 Kirigami Forms 导入失败。检查 SHA-256 为 `fbf7bfa344d722a1fed264a97984a1c1d661ece6d31f1641bd35dc4dae9254d3` 的 Release 成品，确认缺少 `KIconEnginePlugin.so` 及 `libKirigamiFormsPrivateCards.so.6`、`libKirigamiFormsPrivateFlat.so.6`、`libKirigamiFormsPrivateTemplates.so.6`；QML 插件文件虽在，相关依赖仍无法加载。
- **修复：** 在套件最终部署入口中，将 KDE 图标引擎和三项 Kirigami Forms 私有运行库显式交给 `quick-sharun` 收集，并在现有最终完整性检查中确认图标插件和三个 SONAME 文件均可用。使用构建环境已安装软件包的当前文件，不固定版本，不改写用户配色。
- **云端验证：** 在当前成品解包目录补齐匹配的组件后，图标引擎及 Cards、Flat、Templates 插件均能加载；与报错相同的 `org.kde.kirigami 2.20` 导入通过，`Kirigami.ApplicationWindow` 组件可创建。相同配置下，单色图标在 Breeze Dark 中显示浅色、在 Breeze Light 中显示深色；原 `kioworker` 入口仍能启动。
- **验证边界：** 上述云端结果是成品组件和依赖加载检查；完整 AppImage 构建已成功，用户已实机确认 KDE Connect 图形界面及 Dolphin 侧栏单色图标正常，该修复已纳入稳定基线。本次验收不扩大到文件共享功能或整套软件的全部功能。

### 2026-10-22：修复 Haruna 菜单文字与快捷键重叠

- **检查对象与故障：** 基于仓库提交 `a3aa4dd3fd2a2039718a70b4dcf718e439bfb452`，核对 SHA-256 为 `d8e2b1f5d3805111791f1c5526bdca5584e87db9c743c5c2cef5f380eecf59bb` 的现有成品。包内 Haruna 为 1.8.1、Qt 为 6.12.0；真实运行截图中，视图、播放、视频和字幕菜单的动作名称与右侧快捷键互相重叠。
- **设置菜单图标：** [Haruna 1.8.1 的 SettingsMenu.qml](https://github.com/KDE/haruna/blob/v1.8.1/src/qml/Menus/SettingsMenu.qml) 只为“快捷键”设置 `configure-shortcuts` 图标，其他设置项没有指定图标。截图中的空白图标列符合上游实现，不属于漏打包，不额外补造图标。
- **原因与静态依据：** 套件公共运行时 Hook 的 `QT_QUICK_CONTROLS_STYLE=org.kde.breeze` 覆盖了 [Haruna 上游默认的 `org.kde.desktop`](https://github.com/KDE/haruna/blob/v1.8.1/src/main.cpp)。成品内 Breeze 的 `IconLabelShortcutContent.qml` 将快捷键放在普通标签布局之外，未把快捷键宽度计入内容隐式宽度；中文菜单可出现宽度不足。桌面样式的 `MenuItem.qml` 则用 `RowLayout` 分别布局动作名称和快捷键，云端对比已复现两者差异。
- **修改文件与实现：** 仅修改 `kde-suite/deploy_suite_apps.sh` 和本 README。在全部依赖收集完成、最终静态检查前，将原始 sharun 启动器从 `bin/haruna` 改名为 `bin/kde-suite-haruna`，在 `shared/bin/kde-suite-haruna` 创建指向原始 `haruna` 的相对链接，再生成 `bin/haruna` 专用包装。包装只为当前 Haruna 启动设置 `QT_QUICK_CONTROLS_STYLE=org.kde.desktop`，随后经同目录原始 sharun 入口以 `exec` 原样传入 `"$@"`；播放器 ELF、公共运行时 Hook、其他应用样式、两次已验收修复及原有构建检查命令均保留。
- **启动布局取舍：** 云端曾试将原始 sharun 启动器移到 `libexec/kde-suite/haruna`；经 AppRun 启动可用，但未继承 `SHARUN_DIR` 的直接调用返回 SIGILL，不能满足现有构建检查直接执行 `AppDir/bin/haruna` 的用法，因此未采用该布局。最终将原始启动器留在 `bin`，不要求构建环境预先设置 `APPDIR` 或 `SHARUN_DIR`，也不改写已有的 Haruna QML 构建检查。
- **云端验证：** 直接使用成品内 Qt/QML，比较 14 组中文动作与快捷键在 10、13、18 pt 下的布局；Breeze 样式复现重叠，桌面样式的 42 组检查全部分开显示。新入口在无 `APPDIR`/`SHARUN_DIR`、继承现有启动环境、通过 AppRun 启动三种情况下，`--version` 均返回 0 并显示 `haruna 1.8.1`。含空格、中文、URL、空参数和选项分隔符的参数传递及退出状态检查通过；原始启动器和播放器 ELF 的 SHA-256 未变。部署脚本与生成包装的语法、完整 diff 和既有稳定内容保留情况已核对，临时检查程序与日志不进入仓库。
- **验证边界：** 上述云端结果是成品组件布局、依赖加载、入口与参数检查；完整 AppImage 构建与发布已成功，用户于 2026-10-23 明确反馈并提供截图，确认 Haruna 中文菜单动作名称与快捷键不再重叠，该项已完成实机验收。Dolphin 深色主题启动底色异常按已知上游问题保留。

- **后续构建确认（2026-10-22）：** 提交 [`4ac2418d271e4935055f4f662122873ff10c9ae6`](https://github.com/newyorkthink/linux-packaging/commit/4ac2418d271e4935055f4f662122873ff10c9ae6) 对应 [Run `39698105440`](https://github.com/newyorkthink/linux-packaging/actions/runs/39698105440) 的 `Build KDE Suite`、`Build and publish AppImage` 和版本元数据发布步骤均已成功完成，现登记为当前功能源码基准。该结果确认构建与发布通过；实机验收范围仍以已有反馈为准。

### 2026-11-17：Filelight 菜单文字与快捷键重叠的样式兼容处理

- **原始故障与范围：** 修复前用户提供的 Filelight 首页菜单截图显示，“配置”动作名称与快捷键 `Ctrl+Shift+,` 挤在一起；“打开使用手册”“关于 Filelight”仍可显示，中文字符没有缺字方框。原故障为菜单布局重叠。
- **源码依据：** [Filelight 的 `src/main.cpp`](https://github.com/KDE/filelight/blob/176cce0b6ac61127a2d41b0fe26b8f7675d694e4/src/main.cpp#L61) 在环境没有指定样式且平台主题未处理时选择 `org.kde.desktop`；套件现有公共 Hook 指定 `org.kde.breeze`，Filelight 因而不会使用这个默认选择。动作文字与快捷键由上游分别设置，不需要修改翻译字符串。原截图中的现象与本目录已实机验收的 Haruna 菜单故障相似；用户最新实机截图已确认 Filelight 菜单文字与快捷键分开显示。
- **修改文件与实现：** 在 `deploy_suite_apps.sh` 现有 Haruna 包装之后，复用相同入口布局：原 `bin/filelight` 改名为 `bin/kde-suite-filelight`，`shared/bin/kde-suite-filelight` 相对链接指向原始 `filelight`；新的 `bin/filelight` 只为当前进程设置 `QT_QUICK_CONTROLS_STYLE=org.kde.desktop`，再经同目录原始 sharun 入口用 `exec` 原样传递参数。原始 Filelight ELF、Haruna 包装、公共 Hook、KIO worker、图标、输入法和现有构建检查保持原样。
- **来源与必要性：** 已核对 pkgforge-dev 的独立 Filelight 打包，未找到菜单专项修复。本次新增处理来自本仓库已验证的 Haruna 模式，不冒称官方代码。继续使用 Arch 官方仓库二进制与现有 quick-sharun 部署，不改变程序来源、不锁定版本。详见 [官方打包取舍](./docs/pkgforge-differences.md)、[模板差异](./docs/template-deviations.md) 和 [固定配置依据](./docs/hardcoded.md)。
- **实机结果：** 用户于 2026-11-17 提供实机截图，确认“配置…”菜单文字与右侧 `Ctrl+Shift+,` 快捷键分开显示、不再重叠。修复提交为 [`ba88afe97ec8f4b2e42cdc0d99274d2f242ec537`](https://github.com/newyorkthink/linux-packaging/commit/ba88afe97ec8f4b2e42cdc0d99274d2f242ec537)，完整通过记录见 [实机验证](#实机验证)。

### 2026-11-17：复用公共入口并整理应用集成文件

本次是现有打包流程的维护整理，不作为新的应用故障修复或实机验收记录。

- **公共包安装：** `build_core.sh` 的四组依赖和 `build_kde_suite.sh` 的额外应用统一调用 `Common/arch/install_packages.sh`；原有包名、参数顺序和安装阶段均保留。公共入口使用 `yay -S --noconfirm --needed`，已安装且版本一致的包会跳过重复安装，不删除任何既有依赖。
- **产物版本保存：** 保留“主要组件完整包版本 + 功能文件内容”的套件指纹计算；最终调用 `Common/build/save_appimage_version.sh` 检查非空产物、统一产物权限为 `0755` 并保存原版本字符串，原成功提示和临时指纹清理继续保留。
- **文件职责：** `okular_ark.sh` 原样重命名为 `deploy_app_integration.sh`，对应 source、shellcheck 路径和功能文件指纹清单同步更新。集成文件正文和已验证的 KIO、Activities、图标、翻译恢复、MIME、输入法以及 Haruna/Filelight 包装均保持原样。
- **流程定位：** KDE Suite 继续采用已登记的多应用共享挂载专用流程，复用公共安装和产物保存入口，不套用单应用 Qt 模板。当前 matrix 调度说明与真实工作流对齐，未修改 workflow、公共脚本或软件版本清单。
- **后续事项：** DwarFS AppImage 图标、视频信息面板黑屏、深色启动条纹及其他既有事项继续沿用原记录，本轮不实施补丁或重复失败尝试；Filelight 的实机状态仍以其独立记录为准。
- **核对结果：** 已静态核对依赖参数、调用引用、改名前后集成文件内容一致性、版本保存顺序、文件权限和完整差异；本次没有运行本地命令、构建或新增运行测试。

### 2026-11-17：将套件静态资源归入 resources

- **目录整理：** 将 `org.kde.kdesuite.desktop` 与 `kde-suite.svg` 原样移入 `resources/`；两份资源内容及 `0644` 权限不变。
- **引用同步：** 更新 `build_core.sh` 的 `ICON`、`DESKTOP` 和资源复制源路径，以及 `build_kde_suite.sh` 的功能文件指纹清单；输出仍使用原有 AppDir 根图标、Hicolor 图标和 applications desktop 路径，启动器和 desktop 内的名称及执行命令保持原样。
- **核对结果：** 已静态核对所有源路径引用、版本指纹清单、成品路径和移动前后资源内容一致性。本次只做目录维护，没有新增补丁或运行测试。

### 2026-11-17：归类启动器配置与源码

- **目录职责：** 将 `apps.ini` 原样移入 `config/`，将 `kde_suite_launcher.cpp` 原样移入 `src/`；文件内容和 `0644` 权限保持不变。
- **引用同步：** 更新基础脚本的编译输入、清单复制源和相关说明，功能文件指纹使用 `config/apps.ini` 与 `src/kde_suite_launcher.cpp`。编译输出仍为原启动器路径，清单仍安装到 `AppDir/share/kde-suite/apps.ini`，启动器运行时路径与已有功能保持原样。
- **核对结果：** 已静态核对源码包含关系、编译与复制路径、版本指纹和移动前后文件内容一致性。本次为目录维护，没有新增补丁或运行测试。

### 2026-11-17：确认 DwarFS AppImage 图标无法可靠修复

- **现象：** 用户实机截图中，Dolphin 同一目录下部分 AppImage 显示通用图标，其余正常显示应用图标，与既有 DwarFS 已知限制一致。
- **复查结果：** Arch 仓库的 libappimage 仍只支持读取 SquashFS，KDE 对应功能请求仍未解决；上次试过的替代组件没有发布新版本。唯一未试过的方向需要撤掉现有 AppImage 缩略图插件并自写替代实现，属于对上游缺口的本地规避，不实施。
- **处理决定：** 当时用户确认不再在套件侧继续尝试替代缩略图插件；历史原因、重新评估条件及检查过程集中在 [DwarFS 图标记录](./docs/dwarfs-appimage-thumbnail-reference.md)，原 2026-09-12 检查记录已原样迁入该文件。该限制后续已于 2026-11-29 随上游 sidecar 机制移出保留问题清单，见下条记录。
- **文档整理：** 将 `dolphin-palette-reference-20261022.md`、`dolphin-video-preview-black-screen-reference-20261022.md` 按仓库命名规则改为不带日期的 `dolphin-palette-reference.md`、`dolphin-video-preview-black-screen-reference.md`，文件内容不变，本 README 中的链接同步更新。

### 2026-11-29：随上游 quick-sharun 元数据 sidecar 解决 DwarFS AppImage 图标预览

- **变化原因：** 2026-11-28 上游 `pkgforge-dev/Anylinux-AppImages`（`b00d53f`）默认启用 `128 KiB` SquashFS 元数据 sidecar，本仓库同时统一加入 [`.DirIcon` 按需压缩入口](../Common/appimage/prepare_quick_sharun_diricon.sh) 保障高分辨率图标可封装进 sidecar，详见 [quick-sharun 说明](../Docs/packaging-cases/quick-sharun.md#L57-L68)。`kde-suite` 本身未改动 `appimagethumbnail.so` 或 `libappimage`。
- **实机结果：** 2026-11-29 用户 Linux 实机 Dolphin 截图确认，带 sidecar 重建后的多款 quick-sharun AppImage（含 `aionui`、`antigravity-ide`、`chatgpt`、`deepseek-harness-desktop`、`feishu`、`tencent-docs` 等）均已直接在 Dolphin 显示应用图标。
- **处理决定：** 将“DwarFS AppImage 显示通用图标”从当前保留问题清单与未解决限制中移出，按已通过上游 sidecar 机制解决记录；仅尚未带 sidecar 重建的旧包或未附带 sidecar 的第三方非 SquashFS 包仍显示通用图标。完整记录见 [DwarFS 图标记录](./docs/dwarfs-appimage-thumbnail-reference.md)。

## 实机验证

### 2026-11-17：用户实机验证通过

用户已确认 Filelight 实机验证通过。

| 实测项目 | 通过结果 |
| --- | --- |
| 菜单文字与快捷键布局 | “配置…”与右侧 `Ctrl+Shift+,` 快捷键分开显示，不再重叠。 |

## 发布前检查

构建脚本会在压缩前自动检查启动器、`config/apps.ini` 中全部命令、Qt6ct/KFind/KDF、Qt6ct 配色路径迁移 Hook、KIO 服务与插件、SSHFS/FUSE 边界、Qt/Kirigami/Breeze、中文翻译、Fcitx5、MIME、图标、Activities、yt-dlp/Python/EJS/Deno，并在 Xvfb 中启动 Haruna 做 QML 运行时检查。

发布后至少人工确认以下结果：

1. KDE Connect 共享一个小文件，远端设备完整收到。
2. Dolphin“下载服务”能显示列表；无需安装第三方项目。
3. Okular 可通过“打开文档”选择并打开 PDF/Markdown。
4. Haruna 可播放一个本地文件和一个网络链接。
5. Dolphin 可预览常规图片/PDF；视频信息面板的黑屏限制与 Haruna 实际播放分开判断。
6. `sshfs` 只在宿主已安装可用 `/usr/bin/fusermount3` 时验收挂载。
7. KFind 可按名称查找普通文件或文件夹。
8. KDF 可显示宿主磁盘、挂载点、容量和剩余空间。
9. Qt6ct 可打开并读取当前 Qt6 外观配置；分别保存浅色和深色后重新启动仍保持最后选择，并确认 `color_scheme_path` 已从 `/tmp/.mount_*` 迁移到当前用户固定配置目录；整个过程不修改宿主 `/usr`。
10. KDE Suite 启动器保持三列布局，所有应用卡片尺寸一致并固定为 `180×150`。

## GitHub Actions

向 `main` 推送 `kde-suite/**` 下的变更时，`.github/workflows/build.yml` 会根据 `.github/appimage-apps.json` 的 `kde_suite` 条目自动选择 KDE Suite，由 `build_standard` 的独立 matrix 任务执行 `kde-suite/build_kde_suite.sh`，构建并上传 `kde-suite.AppImage`。每个应用仍使用独立 runner 和 Arch 构建容器，套件依赖不会与其他应用串行混用。

本仓库为 Public；正常代码提交和纯文档提交都不需要为了节省 Actions 分钟添加 `[skip ci]`、`[ci skip]`。只要变更命中现有 `push` 条件，就让正式 workflow 正常运行；只有当前任务明确要求跳过 CI 时才使用 skip 标记。

迁移前旧仓库的历史完整构建记录：2026-08-08 的 Run `31241444761` 已成功完成旧 `build_kde` job。该次完整构建约耗时 48 分钟；`quick-sharun` 在整理大量 `AppDir/lib` 依赖和最终处理阶段可能连续十几分钟没有新增网页日志，GitHub 页面会停留在最后一条库软链接输出。只要 job 仍处于运行状态，这种“日志静默”本身不能判断为死锁或失败。

工作流本身不配置构建缓存；相关路径、容器权限、依赖安装、脚本选择和产物目录必须在提交前静态检查。一次完整修改只推送一次 `main`，不要把 Actions 当成 Shell/YAML 基础错误的试运行环境。

### 构建隔离

KDE Suite 会安装大量 Qt6、KF6、Mesa 和 LXQt 相关依赖，必须继续保持独立 GitHub Actions job 和独立 Arch Linux 构建容器，不能与其他 AppImage 项目在同一个容器中串行构建。

原因是这些依赖会保留在容器的 `/usr/lib` 等系统目录中；后续项目使用 `quick-sharun`、动态依赖扫描或通配符收集库文件时，可能把 KDE Suite 的依赖误打包进去。旧仓库曾出现 KDE Suite 依赖被后续 KeePass 构建误收集，导致 KeePass AppImage 从约 120 MB 增长到约 225 MB。

因此 KDE Suite 的维护规则是：独立 job、独立构建容器；`plan` job 只负责选择构建项目和准备 Release，不安装 KDE Suite 的具体构建依赖。

## 更新器版本元数据

KDE Suite 是一个聚合 AppImage，不把 Dolphin、KDE Connect 或其他单一程序的版本冒充为整个套件版本。

构建成功后，`build_kde_suite.sh` 会生成：

```text
kde-suite+linuxpackaging.<12位指纹>
```

并写入 `kde-suite/dist/version.txt`。

该指纹同时包含两类输入：

- **主要组件实际包版本**：Ark、Deno、Dolphin、Filelight、Gwenview、Haruna、KActivityManagerD、KDE Connect、KDF、KFind、Kompare、Konsole、Okular、Qt6ct、yt-dlp。
- **套件自身功能文件内容**：`config/apps.ini`、`build_core.sh`、`build_kde_suite.sh`、各 deploy 脚本（包含 `deploy_app_integration.sh`）、`src/kde_suite_launcher.cpp`，以及 `resources/` 中的 desktop 和图标。

因此：

- 任一主要组件版本变化，更新器版本变化。
- KDE Suite 的打包、部署、启动器或应用清单发生变化，更新器版本变化。
- 组件版本和构建逻辑均未变化时，即使重新运行 Actions、重新生成 AppImage，更新器版本仍保持不变。
- README 等纯说明文件不参与指纹，不会因为文档修改触发软件更新。

workflow 使用 `SOFTWARE_KEY=kde-suite` 上传 `version.txt`，成功构建后把版本与 Release 资产 `kde-suite.AppImage` 的 SHA-256 写入统一 `software_versions.json`。

### 2026-09-16：接入聚合套件版本指纹

仅增加更新器版本元数据与统一清单接入；不修改 KDE Suite 已验证的应用集合、依赖、Qt/KF6、输入法、主题、KIO、Activities、Haruna、yt-dlp、Deno、启动器或运行时逻辑。
