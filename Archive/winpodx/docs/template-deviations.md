# WinPodX 专用打包流程与模板差异

## 采用专用流程的原因

WinPodX 发布的 `winpodx-x86_64.AppImage` 使用 Thin AppImage 布局。本仓库已核对 [上游 v0.12.1](https://github.com/kernalix7/winpodx/releases/tag/v0.12.1) 的发布方式和补丁锚点。构建时动态获取带官方 SHA-256 的最新正式版资产。

1. 上游默认使用 ALSA。构建沿用已有音频补丁，检测到 PulseAudio 或 PipeWire-Pulse 端点时优先使用 Pulse，否则回退到 ALSA。见[上游 RDP 参数](https://github.com/kernalix7/winpodx/blob/a49a1b8ff339c7b3a17d670609a4592fa0687e31/src/winpodx/core/rdp.py#L589-L595)。
2. PySide6 的 `libqxcb.so` 需要额外的 XCB 运行库。构建将 8 个库放入 `PySide6/Qt/lib`，并清除公共库目录中的对应副本。见[上游 FreeRDP 库收集](https://github.com/kernalix7/winpodx/blob/a49a1b8ff339c7b3a17d670609a4592fa0687e31/packaging/appimage/bundle-system-bins.sh#L129-L130)。
3. 构建补齐 `AppRun` 使用的资源目录和私有 Qt 路径，在 `usr/bin` 写入可重定位的托盘入口，并安装标准 hicolor 图标及桌面文件。见[上游 AppRun](https://github.com/kernalix7/winpodx/blob/a49a1b8ff339c7b3a17d670609a4592fa0687e31/.github/workflows/appimage-publish.yml#L108-L124)和[托盘入口查找](https://github.com/kernalix7/winpodx/blob/a49a1b8ff339c7b3a17d670609a4592fa0687e31/src/winpodx/desktop/tray_spawn.py#L156-L161)。

[`appimagetool-direct.sh`](../../../Templates/appimage/appimagetool-direct.sh) 面向已准备好的本地 AppDir。下载和解包上游 AppImage、隔离 Qt 库、应用音频与入口补丁均属于 WinPodX 的准备阶段，因此采用[专用打包流程](../../../Docs/packaging-classification.md#专用打包流程)，工具准备和最终封装沿用模板的公共入口。

## 上游参考复核

2026-11-29 在 `pkgforge-dev` 检索 `winpodx`，未找到对应的打包仓库。[归档前的上游打包参考索引](https://github.com/newyorkthink/linux-packaging/blob/21276e174302ec533f39ae09654b46e88c849392/Docs/upstream-packaging-index.md#L139)中，仓库和构建代码两列留空。

## 公共阶段对齐

| 阶段 | 当前处理 | 依据与影响 |
| --- | --- | --- |
| 初始化与目录 | `Common/linuxdeploy/prepare_build_workspace.sh` 校验 x86_64 架构并准备工作区。 | 清理旧的 `source`、`AppDir` 和 `dist`，重建工具目录和输出目录。 |
| 构建环境与工具 | `Common/apt/install_packages.sh` 安装 Ubuntu 构建依赖，`Common/linuxdeploy/prepare_linuxdeploy_tools.sh --appimagetool` 下载并校验工具和 Type 2 runtime。 | 取代旧 CI 脚本中的 APT 安装和 appimagetool 下载。 |
| 下载与解包 | `Common/github/download_latest_stable_named_asset.sh` 下载官方 AppImage，并用 `Common/archive/extract_appimage.sh` 解包。 | 复用认证 API、官方资产直链及同资产 ID 的认证回退，两条下载路径均校验官方 SHA-256。 |
| 封装与版本保存 | `Common/linuxdeploy/package_appimage.sh` 预处理 AppDir 权限并封装。 | 检查产物非空，输出 SHA-256，并原子写入 `dist/version.txt`。 |

## 保留的专属处理

| 处理 | 代码位置 | 保留原因与影响 |
| --- | --- | --- |
| 核对 FreeRDP 3 | `build_winpodx.sh` | 检查官方内置的 `xfreerdp3`、`wlfreerdp3` 及核心库，继续使用上游提供的二进制和库。 |
| 隔离 Qt 私有 XCB 库 | `build_winpodx.sh` 调用 `Common/apt/download_and_extract_packages.sh`。 | 8 个 XCB 库提取到 Qt 私有目录。公共目录中的对应库清理失败时停止封装。 |
| 音频与 AppRun 补丁 | `patches/patch_appdir.py` | 保留 Pulse/ALSA 回退，写入 `WINPODX_BUNDLE_DIR` 和实际包内 Qt 路径。 |
| 托盘入口与图标 | `build_winpodx.sh` | 托盘通过可重定位的 `usr/bin/winpodx` 启动子进程，hicolor 图标及 desktop 文件来自官方包。 |
