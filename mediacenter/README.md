# JRiver Media Center（AppImage）

本目录用于构建 **JRiver Media Center** 的 Ubuntu 24.04 原生 `linuxdeploy + 官方 appimagetool`（Type 2 SquashFS）AppImage，发布资产名为 `mediacenter.AppImage`。

> 与现有 RunImage 路线 [runimage/jriver-media-center/](../runimage/jriver-media-center/README.md)（产物无后缀，如 `mediacenter36`）互不冲突、各自独立维护。旧版 `quick-sharun` 归档仍保留在 [Archive/jriver/](../Archive/jriver/README.md)，待本版实机验证通过后再另行清理。

## 打包方式与来源

- **构建入口**：[build_mediacenter.sh](./build_mediacenter.sh)（Ubuntu 24.04 原生 runner，不使用 Docker）
- **安装包来源**：通过 `Common/aur/download_deb_source.sh` 解析 AUR `jriver-media-center` 配方，独立下载并按 SHA-256 校验官方 `MediaCenter-{version}-amd64.deb`，自动识别包内主版本（当前 `36`，未来大版本升级自动适配 `37`）。
- **硬编码路径映射**：经 `Common/github/download_default_branch_source.sh` 获取并编译 `VHSgunzo/pathmap` 的 `path-mapping.so`（`LD_PRELOAD` 模式，并注入 `patches/pathmap-eager-dlsym.h` 在启动期预解析全部 `RTLD_NEXT` 符号以避免 `dlopen` 构造函数子线程死锁），在 `AppRun` 中将 `/usr/lib/jriver/Media Center <N>`、`/usr/lib/jriver/MC<N>`、`/usr/share/alsa` 与 `/etc/alsa` 映射到当前 AppImage 挂载路径，避免 `ptrace` 拦截带来的界面滚动与按钮响应延迟。
- **声音与蓝牙输出**：打包 Ubuntu 24.04 同源 `libasound2-plugins`（`libasound_module_pcm_pulse.so` / `libasound_module_ctl_pulse.so`）、`libpulse0`（含 `libpulsecommon`）以及 `/usr/share/alsa`、`/etc/alsa/conf.d`（含 `50-pulseaudio.conf`、`99-pulseaudio-default.conf`），启动时导出 `ALSA_PLUGIN_DIR`、ALSA 配置路径并自动衔接宿主 `PULSE_SERVER`（兼容 PulseAudio 与 `pipewire-pulse`，支持常规播放及蓝牙耳机输出）。
- **内嵌浏览器（JRWeb / CEF）**：从 `libJRCEFWeb.so`（36.0.51+）或 `JRWeb` 自动提取精确 `CEF_VERSION`，经 `Common/download/download_file.sh` 拉取对应官方 CEF minimal 运行库至私有 `cef-runtime`，配合 Ubuntu 24.04 `webkit2gtk-4.1` 子进程及仅针对 `JRWeb.real` 的 `jriver-cef-shutdown-guard.so` 退出保护。
- **专用流程说明**：详见 [模板差异说明](./docs/template-deviations.md)。

## 运行方法

```bash
chmod +x ./mediacenter.AppImage
./mediacenter.AppImage
```

持久配置与媒体库数据写入 `~/.jriver/Media Center <主版本>`，不修改宿主机 `/usr` 或 `/etc`。

## 验收状态

- **静态检查**：已完成全文件人工语法、路径与工作流复核，以及全仓 Git 文件模式检查（`./Scripts/commit/check_file_modes.sh` 通过）；未执行本地构建或本地运行测试。
- **GitHub Actions 构建**：待提交推送并运行 `Build Media Center` Job 后确认。
- **Kali Linux 实机验证**：待构建出包后重点验证主界面启动、简体中文显示、本地音视频播放、常规声音与蓝牙音频输出、`JRWeb` 内嵌网页、Fcitx5 中文输入、文件选择器与影院模式。
