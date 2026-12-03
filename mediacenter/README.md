# JRiver Media Center（AppImage）

## 用途与产物

本目录在 Ubuntu 24.04 原生构建环境中，通过 `linuxdeploy`（GTK3 插件）与官方 `appimagetool`（Type 2 SquashFS）构建 **JRiver Media Center**，固定发布资产为 `mediacenter.AppImage`。正式构建入口为 `.github/workflows/build.yml` 中的 `Build Media Center` 独立 Job，不使用 Docker。

## 打包方式与来源

- **构建入口**：[build_mediacenter.sh](./build_mediacenter.sh)
- **安装包来源**：通过 `Common/aur/download_deb_source.sh` 解析 AUR `jriver-media-center` 配方，独立下载并按 SHA-256 校验官方 `MediaCenter-{version}-amd64.deb`，构建期自动识别包内主版本（当前 `36`，后续大版本升级自动适配）。
- **硬编码路径映射**：通过 `Common/github/download_default_branch_source.sh` 获取 `VHSgunzo/pathmap` 源码，编译 `path-mapping.so`（`LD_PRELOAD` 模式），并在构建期注入 [pathmap-eager-dlsym.h](./patches/pathmap-eager-dlsym.h) 于启动阶段单线程预解析全部 `RTLD_NEXT` 符号。运行时将 `/usr/lib/jriver/Media Center <N>`、`/usr/lib/jriver/MC<N>`、`/usr/share/alsa` 与 `/etc/alsa` 映射到当前 AppImage 挂载路径，不引入 `ptrace` 系统调用拦截开销。
- **声音与蓝牙输出**：打包 Ubuntu 24.04 同源 `libasound2-plugins`（`libasound_module_pcm_pulse.so` / `libasound_module_ctl_pulse.so`）、`libpulse0`（含 `libpulsecommon`）以及 `/usr/share/alsa`、`/etc/alsa/conf.d`（含 `50-pulseaudio.conf` 与由模板复制的 `99-pulseaudio-default.conf`），启动时导出 ALSA 路径并自动衔接宿主 `PULSE_SERVER`（兼容 PulseAudio 与 `pipewire-pulse`）。
- **内嵌浏览器（JRWeb / CEF）**：从 `libJRCEFWeb.so`（36.0.51 起）或 `JRWeb` 自动提取精确 `CEF_VERSION`，经 `Common/download/download_file.sh` 拉取对应官方 CEF minimal 运行库至私有 `cef-runtime`，并仅对 `cef-runtime/*.so*` 剥离 DWARF 调试段以缩小体积；同时部署 Ubuntu 24.04 `webkit2gtk-4.1` 子进程、仅作用于 `JRWeb.real` 的退出保护库 [jriver-cef-shutdown-guard.c](./patches/jriver-cef-shutdown-guard.c)，以及补回 `path-mapping.so` 的 `JRWeb` 包装脚本。
- **主进程启动期 Fontconfig 预初始化与文件选择器空路径兼容**：编译仅作用于 JRiver 主进程的 [jriver-filechooser-empty-path.c](./patches/jriver-filechooser-empty-path.c)，在构造函数恢复只含 `path-mapping.so` 的 `LD_PRELOAD` 后（避免传递到 `JRWeb` 或外部子进程），先于主线程 `dlopen("libJRImage.so")` 在单线程阶段预调用 `libfontconfig.so.1` 的 `FcInit()`，彻底规避 `libpangoft2` 后台线程与宿主 `libfreetype` 动态加载 HarfBuzz 抢占 `_dl_load_lock` 造成的无窗口死锁；同时拦截 `gtk_file_chooser_set_current_folder()` 收到的空字符串并替换为运行时 `$HOME`。
- **专用流程说明**：见 [模板差异说明](./docs/template-deviations.md)。

## 运行方法

下载 Release 中的 `mediacenter.AppImage` 后赋予执行权限并运行：

```bash
chmod +x ./mediacenter.AppImage
./mediacenter.AppImage
```

持久配置与媒体库数据写入 `~/.jriver/Media Center <主版本>`，不修改宿主机 `/usr` 或 `/etc`。

## 实机验证

2026-12-03：基于提交 `5d37309` 构建的 `mediacenter.AppImage`（版本 `36.0.51`，产物约 `326 MiB` / `342 MB`，解包目录约 `1.1G`）在全新环境与已有配置环境中完成实机验收：

- **启动与界面**：启动正常，无死锁，简体中文界面、主题与菜单显示正常。
- **插件与编码器配置**：重启打开 `工具 → 选项 → 编码` 无编码器加载报错弹窗，终端无 `JRLoadLibrary` 报错；`Machine Settings.ini` 中残留临时挂载前缀已自动清零，内置插件还原为 `\[Install Path\]Plugins/...`，用户自定义插件路径保持不变。
- **本地音视频播放与交互**：本地音频、视频及字幕播放正常；切换至 `LD_PRELOAD` 版 `path-mapping.so` 后，播放期间滚动播放列表与点击暂停/停止等按钮响应流畅。
- **声音与蓝牙输出**：音频设备可选 `pulse [ALSA]`，常规音频与蓝牙音频输出正常。
- **文件选择器与输入法**：全新重置环境下首次打开 `文件 → 打开媒体文件` 直接进入用户主目录，不再弹出 `无法显示文件夹内容：不支持该操作`；已有配置环境下正常打开上次访问目录；支持 Fcitx5 简体中文输入。
- **内嵌网页（JRWeb / YouTube）**：YouTube 页面加载、视频播放、音频输出以及网页搜索框 Fcitx5 简体中文输入均正常，终端无 `JRLoadLibrary` 报错。

2026-12-03：基于提交 `ac3e67b` 重建并实机复测，确认通过 Rofi 等桌面启动器以及终端启动时均可直接弹出主界面，不再卡在 3 线程无窗口状态；常规播放与退出日志无缺库或显卡驱动报错。

## 维护说明与已知限制

- **保留关键兼容机制**：`patches/pathmap-eager-dlsym.h`（防 `path-mapping.so` 懒解析 `dlsym` 启动死锁）、`patches/jriver-filechooser-empty-path.c`（主进程单线程预初始化 Fontconfig 防止 `dlopen("libJRImage.so")` 期间触发宿主 `libfreetype` 动态加载 HarfBuzz 导致无窗口死锁，并拦截首次文件选择器空路径报错）、主程序 `PATHMAP_REVERSE=1` 与 `Machine Settings.ini` 残留挂载前缀清洗（防止向配置写入临时挂载路径导致插件失效）、`JRWeb` 包装脚本独立保持 `PATHMAP_REVERSE=0` 并补回 `path-mapping.so`（应对主程序覆写 `LD_PRELOAD=libcef.so`）以及 `cef-runtime/*.so*` 调试段裁剪均已由实机问题验证，未经复测不要随意移除。
- **非终端启动（Rofi / 窗口管理器直接拉起）无窗口的排查边界**：此前在旧版 RunImage、旧版 `quick-sharun` 及 `linuxdeploy` 路线中均出现过“终端启动正常出窗、Rofi 或窗口管理器直接执行卡在 3 线程 / 0% CPU 无窗口”的现象。已通过绕开 Rofi 直接执行 `i3-msg 'exec --no-startup-id mediacenter'` 复现以及 `strace -f` + 动态库反汇编证实，**该问题与 `rofi/` 打包路线无关（不要为此改动 `rofi/` 或切换 `rofi` 打包方式）**，根因是上游 `libJRImage.so` 静态构造函数与宿主新版 `libfreetype` 动态加载 HarfBuzz 争抢 `_dl_load_lock` 造成的 AB-BA 死锁（详情见下方变更记录）；清空 fontconfig 缓存反而会强制触发缓存重建，切勿把清缓存、改 `TERM` / `XDG_SESSION_TYPE` 或改启动器当作修复方向。
- **文件选择器侧边栏虚拟位置不启用属预期行为**：为避免跨发行版 GVFS / Portal ABI 冲突导致文件选择器崩溃，`AppRun` 固定设置 `GIO_USE_VFS=local` 与 `GTK_USE_PORTAL=0`；本地目录浏览与首次进入主目录均正常，手动点击侧边栏的“最近使用 / 回收站”虚拟位置不提供支持。
- **影院视图（Theater View）鼠标点击卡顿属上游问题**：在部分 X11 平铺窗口管理器环境下，进入影院视图后用鼠标点击画面会导致画面卡住，而键盘方向键、`Enter`、`Esc` 交互正常，切换全屏快捷键也可立即恢复响应。该现象在不同打包路线及关闭合成器、关闭全屏与浮动后均一致复现，属于上游 Linux OpenGL 渲染行为，并非本 AppImage 打包引入。
- **播放开头短暂停顿与内置预缓冲设置有关**：JRiver 默认音频预缓冲为 `6 秒`，开始播放媒体时界面可能伴随短暂等待；在软件内 `工具 → 选项 → 音频 → 设置 → 预缓冲` 调小数值（改后需先停止回放再生效）可相应缩短停顿。
- **多个同名“播放器”标签页会抢占画面**：若主界面标签栏同时打开多个 `播放器` 标签页，非当前占用画面的标签页会显示灰底图标并提示“此区域显示属于不同的窗口”，关闭多余的同名标签页只保留一个即可。
- **启动时在平铺窗口管理器下会自动切到目标工作区属上游行为**：在 i3wm 等窗口管理器中配合 `assign` 将 JRiver 分配到指定工作区后，无论从终端还是桌面启动器启动，都会立即切到该工作区。反汇编核实上游 `libJRTools.so`（`0x2f5c1d`）发送 `_NET_ACTIVE_WINDOW` 时将来源字段 `data.l[0]` 写死为 `2`（Pager 来源），会绕过窗口管理器的防抢焦策略；这属于上游 X11 行为，与打包和启动器无关，当前不作拦截。
- **偶发空指针闪退与首次播放偶发灰屏记录**：`systemd-coredump` 与反汇编核实，上游闭源库 `libJRDisc.so`（`+0x12f718`）和 `libJRTools.so`（`+0x2f1d4d`）在获取主应用指针后存在漏判空导致的偶发 `SIGSEGV`（`segfault at 0`）；该崩溃在 `ac3e67b` 之前就已出现，与打包补丁无关，需待官方后续版本修复。另外实机曾偶发首次启动播放视频停在纯深灰画面、重启后恢复正常的现象，运行日志与内核日志均无报错，原因尚未确认，留待后续复现并抓到现场日志后再排查。

## 修复与变更记录

以下按时间顺序分别记录构建与实机排查过程中解决的各项独立问题，便于后续维护者直接查阅定位。

### 2026-12-02：新建 Ubuntu 24.04 原生 linuxdeploy 专用构建（`75bfd5f`）

- **背景与问题**：建立不依赖 Docker 的 Ubuntu 24.04 原生 `linuxdeploy + 官方 appimagetool` 打包流程，同时解决 JRiver 36.0.51+ 的多项运行时适配问题：CEF 从 `JRWeb` 拆分到 `libJRCEFWeb.so`、官方 `Logo.png` 尺寸为 `200×200` 不满足标准图标要求、`Plugins/libout_Main.so` 缺少 ALSA Pulse 插件导致无声和无蓝牙输出、GTK3 文件选择器混用 GVFS / Portal 易崩溃、缺少 Fcitx5 GTK3 输入模块以及 `linuxdeploy` 重复复制 JRiver / CEF 私有库。
- **修改文件**：`mediacenter/build_mediacenter.sh`、`mediacenter/patches/prepare_jriver_runtime.sh`、`mediacenter/patches/finalize_jriver_appdir.sh`、`mediacenter/patches/jriver-cef-shutdown-guard.c`、`.github/appimage-apps.json`、`.github/workflows/build.yml`。
- **具体处理**：
  - 通过 `Common/aur/download_deb_source.sh` 下载校验官方 DEB，自动识别 `mediacenter<N>` 主版本，清理 DEB 中的系统级 `etc/security`、`etc/apt` 及辅助安装器 `.desktop`。
  - 按 `libJRCEFWeb.so` 优先、`JRWeb` 回退的顺序提取精确 `cef_binary_*_linux64` 版本并拉取官方 minimal 运行库，编译 `jriver-cef-shutdown-guard.c` 并补齐 `webkit2gtk-4.1`。
  - 随包部署 Ubuntu 24.04 的 `libasound2-plugins`、`libpulse0`（含 `libpulsecommon`）和 ALSA 配置（将 `99-pulseaudio-default.conf.example` 复制为 `99-pulseaudio-default.conf`），在 `AppRun` 中衔接宿主 `PULSE_SERVER`。
  - 在 `AppRun` 中设置 `GIO_USE_VFS=local`、`GTK_USE_PORTAL=0`，清除 GTK hook 强制主题，并动态生成当前挂载路径的 Fcitx5 / IBus `immodules.cache`。
  - 将官方 `200×200` `Logo.png` 转为 `256×256` PNG；封装前清理 `AppDir/usr/lib/` 中重复复制的 JRiver 与 CEF 私有库，避免体积翻倍及 CEF 的 `libEGL.so` 干扰图形栈。
- **已知结果**：GitHub Actions 首次构建通过；实机验证确认启动、简体中文、常规声音与蓝牙输出、文件选择器、本地播放、`JRWeb` / YouTube 及 Fcitx5 中文输入均可用。

### 2026-12-02：裁剪 CEF 私有库 DWARF 调试段缩小产物（`eba9f6b`）

- **现象**：初版 `mediacenter.AppImage` 体积约 `536M`，解包后约 `2.1G`。
- **根因**：官方 CEF minimal 运行库中的 `cef-runtime/libcef.so` 等 5 个共享库包含约 `1.4G` 未剥离的 DWARF 调试信息（`debug_info`）。
- **修改文件**：`mediacenter/patches/prepare_jriver_runtime.sh`、`mediacenter/docs/template-deviations.md`。
- **具体处理**：仅对 `$CEF_PRIVATE_DIR/*.so*` 执行 `strip --strip-debug` 移除调试段并保留动态符号表；继续保持 `NO_STRIP=1`，不触碰 JRiver 闭源主程序和私有插件。
- **已知结果**：产物由 `536M` 降至约 `327M`，解包体积由 `2.1G` 降至约 `1.1G`（`libcef.so` 由 `1.4G` 降至 `371M`），实机确认内嵌浏览器与播放功能无回归。

### 2026-12-02：路径映射由 ptrace 切换为 LD_PRELOAD 消除滚动与按钮延迟（`d484213`）

- **现象**：视频播放期间滚动播放列表存在卡顿，暂停、停止等界面按钮响应有延迟；进程监控显示 `pathmap` 单进程 CPU 占用偏高，而未挂 `ptrace` 的对照环境滚动流畅。
- **根因**：初版采用 `VHSgunzo/pathmap` 的 `ptrace` 追踪器（`usr/libexec/pathmap`）拦截硬编码路径。视频播放时解码、渲染、音频和界面等十余个线程高频发起系统调用，全部被单线程 `ptrace` 追踪器逐条暂停处理，拖慢了 X11 UI 事件响应。
- **修改文件**：`mediacenter/build_mediacenter.sh`、`mediacenter/patches/prepare_jriver_runtime.sh`、`mediacenter/patches/finalize_jriver_appdir.sh` 及相关文档。
- **具体处理**：改用 `VHSgunzo/pathmap` 同仓库提供的零 `ptrace` 方案 `path-mapping.so`（`LD_PRELOAD`），仅在进程内拦截带路径参数的 `libc` 函数；同时保留 `PATHMAP_RELSYMLINK=1` 与 `PATHMAP_REVERSE=0`（上游默认开启反向映射，关闭可防止子进程中 `readlink -f`/`pwd` 被改写回 `/usr/lib/jriver/...`）。
- **已知结果**：去掉 `ptrace` 进程后暴露出下文 `b07178a` 的启动死锁；在 `b07178a` 修复后实机确认滚动和按钮响应流畅。

### 2026-12-02：启动期预解析 path-mapping.so 全部 RTLD_NEXT 符号修复无界面死锁（`b07178a`）

- **现象**：切换 `path-mapping.so` 后启动 `mediacenter.AppImage` 长期不显示窗口，进程停在 3 个线程、约 `38M` 内存、`0%` CPU。
- **根因**：通过 `PATHMAP_DEBUG=2`、`strace` 与 `objdump` 反汇编定位到 AB-BA 死锁：主线程调用 `dlopen("libJRImage.so")` 时持有 glibc 动态链接器全局锁 `_dl_load_lock`，随后在 `libJRImage.so` 的 C++ 静态构造函数中派生工作线程初始化 fontconfig 并阻塞等待该线程返回；工作线程首次调用 `readlink("/etc/fonts/fonts.conf")` 时，上游 `path-mapping.so` 懒加载调用 `dlsym(RTLD_NEXT, "readlink")` 反向请求 `_dl_load_lock`，两线程永久互等。同时核查确认 `path-mapping.so` 已完整导出包含 `dlopen`、`dlmopen`、`posix_spawn`、`posix_spawnp` 在内的全部 129 个符号，此前单独新增的 `jriver-dlopen-remap.c` 属于重复拦截。
- **修改文件**：新增 `mediacenter/patches/pathmap-eager-dlsym.h`，删除 `mediacenter/patches/jriver-dlopen-remap.c`，更新 `mediacenter/patches/prepare_jriver_runtime.sh`、`mediacenter/patches/finalize_jriver_appdir.sh`、`mediacenter/build_mediacenter.sh` 及文档。
- **具体处理**：构建期先编出初版 `path-mapping.so`，通过 `nm -D --defined-only -P` 自动提取全部导出函数符号生成按字节序排序的 `pathmap-eager-symbols.h`；在临时源码 `path-mapping.c` 注入 `pathmap-eager-dlsym.h` 重编译，在进程启动的单线程阶段由 `__attribute__((constructor(101)))` 一次性预解析全部 `RTLD_NEXT` 指针（并清空 `dlerror()`、恢复 `errno`），运行时通过无锁二分查找直接返回函数指针；构建期再用 `objdump -d` 校验 `dlsym@plt` 调用点已从 129 处收敛至 `1..4` 处，避免补丁静默失效。
- **已知结果**：实机启动立即弹出主界面，播放期间滚动列表与按钮响应流畅。

### 2026-12-03：JRWeb 包装脚本补回 path-mapping.so 修复内嵌网页与 YouTube 空白（`6ec2eba`）

- **现象**：切换 `LD_PRELOAD` 方案后，打开 `JRWeb` / YouTube 网页区域空白，终端连续报错 `ERROR in JRLoadLibrary: error=/usr/lib/jriver/Media Center 36/libJRTools.so: cannot open shared object file: No such file or directory`。
- **根因**：全量检查 JRiver 二进制与共享库字符串确认，`mediacenter36` 启动 `JRWeb` 子进程时会硬编码覆写 `LD_PRELOAD=libcef.so`（也是全程序唯一改动 `LD_PRELOAD` 的位置），清除了 `AppRun` 导出的 `path-mapping.so`，使 `JRWeb.real` 失去 `/usr/lib/jriver/...` 的路径映射。
- **修改文件**：`mediacenter/patches/prepare_jriver_runtime.sh`、`mediacenter/docs/template-deviations.md`。
- **具体处理**：在 `JRWeb` 包装脚本中补回 `PATH_MAPPING`、`PATHMAP_RELSYMLINK=1`、`PATHMAP_REVERSE=0`，并用去重 `case` 将 `$APPDIR/usr/lib/path-mapping.so` 追加至 `LD_PRELOAD` 末尾（顺序为 `jriver-cef-shutdown-guard.so:libcef.so:path-mapping.so`）。经 `nm -D` 核实 `libcef.so` 不导出任何 POSIX 文件或 `dlopen` 符号，此顺序既能让退出保护库拦截 `cef_shutdown`，又能让 `path-mapping.so` 的 `constructor(101)` 先于 `libcef.so` 完成预解析。
- **已知结果**：基于提交 `6ec2eba` 重建后实机验证通过，YouTube 正常加载播放，网页内 Fcitx5 中文输入可用，终端无 `JRLoadLibrary` 报错。

### 2026-12-03：开启主程序反向路径映射并自动清洗 Machine Settings.ini 残留挂载前缀（`253cdf7`）

- **现象**：重启 `mediacenter.AppImage` 打开设置后弹窗提示“载入所选的编码器时遇到问题。已自动选择默认编码器。”，终端报错 `ERROR in JRLoadLibrary: error=/tmp/.mount_mediac.../usr/lib/jriver/Media Center 36/Plugins/libenc_Main.so: cannot open shared object file: No such file or directory`。
- **根因**：主程序先前使用 `PATHMAP_REVERSE=0`，导致 `mediacenter36` 调用 `realpath()` / `getcwd()` 取得带随机临时挂载前缀的路径（`/tmp/.mount_mediac.../usr/lib/jriver/Media Center 36/Plugins/...`）；JRiver 写入 `Machine Settings.ini` 时将中间的 `/usr/lib/jriver/Media Center 36/` 替换为 `\[Install Path\]`，在条目开头残留了临时挂载目录（如 `Path="/tmp/.mount_mediac...\[Install Path\]Plugins/libenc_Main.so"`），下次启动挂载目录变化后即失效。
- **修改文件**：`mediacenter/build_mediacenter.sh`、`mediacenter/docs/template-deviations.md`、`mediacenter/README.md`。
- **具体处理**：将 `AppRun` 中主程序的 `PATHMAP_REVERSE` 改为 `1`（使 `getcwd()` / `realpath()` / `readlink()` 还原回稳定的 `/usr/lib/jriver/...`，`JRWeb` 包装脚本继续独立保留 `PATHMAP_REVERSE=0`）；同时在 `AppRun` 启动前检查 `$JRIVER_HOME/Settings/Machine Settings.ini`，将已有 `Path="<临时前缀>\[Install Path\]` 还原为 `Path="\[Install Path\]`，保留原文件 BOM、CRLF 及用户自定义插件路径。
- **已知结果**：基于提交 `253cdf7` 重建后实机复测通过，打开 `工具 → 选项 → 编码` 不再弹窗，终端无 `JRLoadLibrary` 报错，`Machine Settings.ini` 中临时挂载路径残留清零且用户自定义插件路径完好保留。

### 2026-12-03：拦截文件选择器空路径调用修复首次打开文件报错（`5d37309`）

- **现象**：全新环境首次运行 `mediacenter.AppImage` 并打开 `文件 → 打开媒体文件` 时，文件选择器弹窗报错 `无法显示文件夹内容：不支持该操作`，路径栏显示无效位置图标；手动切换至主目录并打开过文件后第二次不再报错。
- **根因**：首次启动时 `User Settings.ini` 尚未记录 `Directory - Last Open File`，上游 `libJRTools.so` 创建 GTK3 文件选择器后直接调用 `gtk_file_chooser_set_current_folder(chooser, "")`。GTK3 将空字符串传给 GIO 的 `g_file_new_for_path("")`，构造出不支持目录列举的 `GDummyFile` 并返回 `G_IO_ERROR_NOT_SUPPORTED`。
- **修改文件**：新增 `mediacenter/patches/jriver-filechooser-empty-path.c`，更新 `mediacenter/patches/prepare_jriver_runtime.sh`、`mediacenter/patches/finalize_jriver_appdir.sh`、`mediacenter/build_mediacenter.sh` 及文档。
- **具体处理**：编译仅拦截 `gtk_file_chooser_set_current_folder()` 的轻量化兼容库 `jriver-filechooser-empty-path.so`（构建期校验导出符号并在封装前核验文件存在），收到空字符串 `""` 时替换为运行时 `$HOME`，非空路径与 `NULL` 原样透传；在 `AppRun` 启动主程序前记录只含 `path-mapping.so` 的 `JRIVER_FILECHOOSER_SAVED_PRELOAD` 并前置加载该库，由库构造函数立即恢复 `LD_PRELOAD`，避免传递到 `JRWeb` 或其他子进程。
- **已知结果**：基于提交 `5d37309` 重建后实机复测通过：全新重置环境首次打开文件选择器直接进入用户主目录、无报错弹窗；已有配置环境正常保留并打开上次目录，主程序播放与浏览均无回归。

### 2026-12-03：启动期单线程预初始化 Fontconfig 修复非终端启动无 GUI 死锁（`ac3e67b`）

- **现象**：从桌面启动器（如 Rofi）或直接经窗口管理器（如 `i3-msg 'exec --no-startup-id mediacenter'`）启动 `mediacenter.AppImage` 时，后台存在 `mediacenter36` 进程但始终不弹出 X11 窗口，进程停在 3 个线程、约 `30M` 内存、`0.0%` CPU；同一成品在终端中运行却能正常显示 GUI。该现象在历史 RunImage 与 `quick-sharun` 路线中也曾反复出现，且首个实例卡死后再次启动会继续卡在后台。
- **直接证据与根因（`strace -f` + `/proc` + 反汇编实证）**：
  1. **排除启动器打包问题**：完全绕开 `rofi.AppImage`，直接通过 `i3-msg 'exec --no-startup-id mediacenter'` 启动仍稳定复现无窗口卡死，证实触发点不在 `rofi/`。
  2. **抓到精确 AB-BA 死锁链**：以 `APPIMAGE_EXTRACT_AND_RUN=1 strace -f` 采集卡死现场并结合宿主动态库反汇编，确认与 `b07178a` 同属 `dlopen("libJRImage.so")` 持锁期间的跨线程死锁，但此次触发者是宿主新版 `libfreetype.so.6`：
     - **主线程持锁等待工作线程**：`mediacenter36` 主线程在 `dlopen("libJRImage.so")` 期间持有 glibc 动态链接器全局锁 `_rtld_global._dl_load_lock`；`libJRImage.so` 的静态构造函数触发 `libpangoft2-1.0.so.0`，派生工作线程（`[pango] fontcon`）执行 `FcInit()`，主线程随即阻塞在 `libpangoft2` 条件变量等待工作线程返回，**期间未释放 `_dl_load_lock`**。
     - **缓存未命中触发 FreeType 扫描**：经窗口管理器 / 启动器拉起时，若继承了含 `/etc` 的 `XDG_DATA_DIRS` 与跨版本共享缓存目录（例如 `~/.cache/AppImage-Cache/fontconfig` 中 `.cache-9` 实际指向版本 `12` 的缓存文件），或任何系统首次运行/缓存缺失过期，Fontconfig 的 `FcInit()` 会把对应目录（本次现场为 `/etc/fonts`）判定为需重建，持有缓存文件 `F_WRLCK` 写锁进入 `FcDirCacheScan()` → `FcFreeTypeQueryAll()` → `FT_Init_FreeType()`。
     - **工作线程反向争抢 `_dl_load_lock`**：宿主新版 `libfreetype6`（`>= 2.13.3`，实测为 `2.14.3`，启用动态 HarfBuzz 支持）在 `FT_Init_FreeType()` 的自动微调器初始化中调用 `dlsym(RTLD_DEFAULT, "hb_version_atleast")`（未加载时继续 `dlopen("libharfbuzz.so.0", RTLD_LAZY | RTLD_GLOBAL)`），反向请求 **`_rtld_global._dl_load_lock`**。
     - **永久互等与锁级联**：主线程持有 `_dl_load_lock` 等待 Pango 工作线程，工作线程等待 `_dl_load_lock` 无法唤醒主线程，双方永久卡死在 `FUTEX_WAIT_PRIVATE`；同时工作线程未释放该 fontconfig 缓存文件的 `POSIX ADVISORY WRITE` 锁，导致后续再次启动在 `fcntl(F_SETLKW)`（`wchan=fcntl_setlk`）上继续卡死。
  3. **为何历史猜测均无效**：清理 fontconfig 缓存反而必然触发 `FcDirCacheScan()` → `FT_Init_FreeType()`；修改 `TERM`、`XDG_SESSION_TYPE`、stdio 重定向或替换启动器均不能打破上述 `_dl_load_lock` 持锁顺序。
- **修改文件**：`mediacenter/patches/jriver-filechooser-empty-path.c`、`mediacenter/README.md`、`mediacenter/docs/template-deviations.md`。
- **具体处理**：反汇编核实 `libpangoft2-1.0.so.0` 的 `fontcon` 线程仅调用 `FcInit()`，而 `libfontconfig.so.1` 的 `FcInit()`（`FcConfigEnsure()`）只要检测到进程全局 `_fcConfig` 已初始化即直接快路径返回 `FcTrue`，不再扫描目录、不再调用 FreeType，也不再触碰 `_dl_load_lock`。因此在仅作用于 `mediacenter36` 主进程的 `mediacenter/patches/jriver-filechooser-empty-path.c` 构造函数中，在立即恢复只含 `path-mapping.so` 的 `LD_PRELOAD` 后、进入 `main()` 与 `dlopen("libJRImage.so")` 之前的单线程阶段，新增 `preinit_fontconfig()` 通过 `dlopen("libfontconfig.so.1", RTLD_LAZY | RTLD_LOCAL)` 解析并调用一次 `FcInit()`（保留库句柄不 `dlclose` 以保持 `_fcConfig` 驻留，并清理 `dlerror()`、恢复 `errno`）。
- **已知结果**：基于提交 `ac3e67b` 重建后实机复测通过，通过 Rofi 与终端启动均可直接弹出主界面，不再出现 3 线程无窗口死锁。
