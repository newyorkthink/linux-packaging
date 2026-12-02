# Media Center 模板差异说明

本应用经用户逐次授权采用 **Ubuntu 24.04 原生 `linuxdeploy + 官方 appimagetool` 专用构建流程**，不新增第 14 份固定模板。脚本分区、固定注释和公共工具调用对齐 [AppDir / appimagetool 打包规范](../../linuxdeploy_projects.md) 与 [linuxdeploy 固定注释标准](../../Docs/linuxdeploy-comments.md)。

## 为什么无法直接套用 `linuxdeploy-gtk-deb.sh`

1. **来源入口不同**：JRiver 官方 DEB 通过 AUR `jriver-media-center` 元数据动态解析地址并校验 SHA-256（`Common/aur/download_deb_source.sh`），而非 GitHub Release 或固定直链。
2. **硬编码绝对路径**：官方二进制 `mc<N>`、`libJRTools.so`、`Plugins/libout_Main.so` 等硬编码 `/usr/lib/jriver/Media Center <N>`，需通过 `VHSgunzo/pathmap` 的 `path-mapping.so`（`LD_PRELOAD`）在进程内完成路径映射，避免 `ptrace` 拦截引起播放期间滚动卡顿与按钮延迟；同时注入 `patches/pathmap-eager-dlsym.h` 在启动期单线程预解析全部 `RTLD_NEXT` 符号，消除 `dlopen("libJRImage.so")` 构造函数派生的 fontconfig 初始化线程触发懒加载 `dlsym` 时与 `_dl_load_lock` 互等死锁。
3. **ALSA → PulseAudio / 蓝牙音频桥接**：`Plugins/libout_Main.so` 仅直接链接 `libasound.so.2`，需显式随包部署 Ubuntu 24.04 的 `libasound2-plugins`、`libpulse0`（含 `libpulsecommon`）、`/usr/share/alsa` 与 `/etc/alsa/conf.d`（`50-pulseaudio.conf`、`99-pulseaudio-default.conf`），并在 `AppRun` 中导出 ALSA 路径与宿主 `PULSE_SERVER`。
4. **私有 CEF 运行库与 WebKitGTK 4.1**：JRiver 36.0.51 起将 CEF 拆分至 `libJRCEFWeb.so`（旧版位于 `JRWeb`），需在构建期自动读取精确 `cef_binary_*_linux64` 版本并经 `Common/download/download_file.sh` 拉取对应官方 CEF minimal 运行库至私有 `cef-runtime`，同时部署 `webkit2gtk-4.1` 子进程与仅作用于 `JRWeb.real` 的退出保护库。
5. **GTK3 文件选择器首次空路径兼容**：首次启动尚未生成 `Directory - Last Open File` 时，上游 `libJRTools.so` 会向 `gtk_file_chooser_set_current_folder()` 传入空字符串 `""`，使 GIO 构造 `GDummyFile` 并弹出 `不支持该操作` 报错；需编译并仅对主进程预加载 `patches/jriver-filechooser-empty-path.c`，将空路径替换为运行时 `$HOME` 后立即恢复原 `LD_PRELOAD`。

## 专属处理位置与依据

| 阶段 | 处理文件 / 位置 | 用途与依据 |
| --- | --- | --- |
| 准备构建环境 | `build_mediacenter.sh` | 安装 GTK3、`libasound2-plugins`、`libpulse0`、`libwebkit2gtk-4.1-dev`、`fcitx5-frontend-gtk3`、`imagemagick` 及 DEB 声明的图形/多媒体运行库。 |
| 下载并准备应用 | `build_mediacenter.sh` | 使用 `Common/aur/download_deb_source.sh` 匹配 `MediaCenter-{version}-amd64.deb` 并校验 SHA-256，保留原始 `/usr/lib/jriver` 布局。 |
| 准备桌面资源和运行库 | `patches/prepare_jriver_runtime.sh` | 自动识别 `MC_VER`；清理系统级 `etc/security` 与辅助安装器 desktop；经 `Common/github/download_default_branch_source.sh` 拉取 `VHSgunzo/pathmap`，提取 `path-mapping.so` 导出的全部函数符号并注入 `patches/pathmap-eager-dlsym.h` 重编译（启动期单线程预解析全部 `RTLD_NEXT` 符号并用 `objdump` 校验 `dlsym@plt` 收敛）；自动匹配并经 `Common/download/download_file.sh` 拉取私有 CEF，并仅对 `cef-runtime/*.so*` 执行 `strip --strip-debug` 移除 DWARF 调试段；编译 `patches/jriver-cef-shutdown-guard.c` 与 `patches/jriver-filechooser-empty-path.c`（校验 `gtk_file_chooser_set_current_folder` 导出符号）并生成 `JRWeb` 包装器（同时补回被 `mediacenter<N>` 覆写 `LD_PRELOAD=libcef.so` 清掉的 `path-mapping.so` 与 `PATH_MAPPING`）；补齐 `webkit2gtk-4.1`、ALSA/Pulse 插件与配置、Fcitx5 GTK3 输入模块；修正官方 desktop 并把 200×200 `Logo.png` 转为 256×256 `mediacenter.png`。 |
| 准备 AppRun | `build_mediacenter.sh` | 内联完整启动脚本：设置简体中文 locale、清除 GTK hook 强制主题、`GIO_USE_VFS=local`、`GTK_USE_PORTAL=0`、动态生成 Fcitx5/IBus `immodules.cache`、配置 ALSA/Pulse/WebKitGTK 环境变量、按需同步用户默认数据目录、清洗 `Machine Settings.ini` 中可能残留的旧挂载目录前缀，并在 `exec` 前以 `PATHMAP_REVERSE=1` 通过 `LD_PRELOAD` 加载预解析 `dlsym` 的 `path-mapping.so`，同时仅为主进程前置加载 `jriver-filechooser-empty-path.so`（加载后立即按 `JRIVER_FILECHOOSER_SAVED_PRELOAD` 恢复仅含 `path-mapping.so` 的 `LD_PRELOAD`）后直接启动 `usr/bin/mediacenter<N>`（`JRWeb` 包装脚本独立保持 `PATHMAP_REVERSE=0`）。 |
| 核心打包 | `build_mediacenter.sh` | 设置 `NO_STRIP=1` 保留闭源二进制与 CEF 符号，通过单行 `linuxdeploy --plugin gtk` 显式扫描核心共享库、`JRWeb.real`、`libcef.so`、`WebKit*Process`、ALSA Pulse 插件与 `im-fcitx5.so` 依赖。 |
| 整理产物 | `patches/finalize_jriver_appdir.sh` | 删除 `linuxdeploy` 重复复制到 `AppDir/usr/lib/` 的 JRiver/CEF 私有库（防止体积重复及 CEF `libEGL.so` 遮蔽宿主图形库），并在最终封装前检查核心运行文件（含 `jriver-filechooser-empty-path.so`）齐全。 |
