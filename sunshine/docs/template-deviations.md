# Sunshine 专用打包流程与模板差异

## 采用专用流程的原因

为兼容现有 NVIDIA 驱动的 CUDA 和 NVENC 要求，构建固定使用官方 Arch 包 `2025.924.154138`。本仓库的 `original-package-archive` 将其保存为 `sunshine-2025.924.154138.pkg.tar.zst`，归档资产的 SHA-256 与上游原包一致。见[上游 Release](https://github.com/SunshineStream/Sunshine/releases/tag/v2025.924.154138)和[原始包归档](https://github.com/newyorkthink/linux-packaging/releases/tag/original-package-archive)。

[`arch-native.sh`](../../Templates/quick-sharun/arch-native.sh) 从系统软件仓库直接安装主包及其依赖，缺少下载固定归档包并核验本地包的阶段。Sunshine 按[专用打包流程](../../Docs/packaging-classification.md#专用打包流程)接入公共入口，公共阶段沿用模板结构和[固定注释](../../Docs/quick-sharun-comments.md)。

## 上游参考复核

2026-11-29 在 `pkgforge-dev` 检索 `sunshine`，未找到对应打包仓库。[上游打包参考索引](../../Docs/upstream-packaging-index.md)的仓库和构建代码两列留空。

## 公共阶段对齐

| 阶段 | 当前处理 | 依据与影响 |
| --- | --- | --- |
| 初始化 | 启用 Bash 严格模式并进入脚本所在目录。 | 与 `arch-native.sh` 的初始化一致。 |
| 基础工具与依赖 | 先调用 `Common/arch/install_packages.sh --base`，再单独安装 Sunshine 的运行及硬件加速依赖。 | `gcc`、`base-devel`、`wget`、`binutils`、`patchelf`、`coreutils`、`appstream-glib`、`desktop-file-utils`、`util-linux`、`zsync`、`avahi`、`curl`、`libdrm`、`openssl`、`which`、`xdg-desktop-portal` 和 `ibus` 由 `--base` 安装。应用依赖行保留其余原有依赖，包括 `xorg-server` 和 `xorg-server-common`。 |
| 工作区准备 | `Common/build/prepare_x86_64_workspace.sh` 清理 `AppDir`、`dist` 和 `work`，重新创建 `dist` 与 `work`。 | `quick-sharun` 创建 `AppDir`，下载的归档包写入 `work`。 |
| 版本读取与封装 | 公共入口从已安装的 `sunshine` 包读取版本。`quick-sharun` 扫描 `/usr/bin/sunshine` 后封装 AppImage。 | 公共保存入口检查产物非空，将 AppImage 权限设为 `0755`，并写入 `dist/version.txt`。 |

## 保留的专属处理

| 处理 | 代码位置 | 保留原因与影响 |
| --- | --- | --- |
| 下载固定归档包 | `build_sunshine.sh` 调用 `Common/github/download_tagged_release_asset.sh --sha256`。 | 从 `original-package-archive` 下载 `sunshine-2025.924.154138.pkg.tar.zst` 并校验固定 SHA-256，取代原有的 `wget` 与手写校验。 |
| 校验并安装本地 Arch 包 | `build_sunshine.sh` 调用 `Common/arch/install_packages.sh --local-package`。 | 安装前再次校验 SHA-256，并核对 `.PKGINFO` 中的包名 `sunshine`、架构 `x86_64` 和上游版本 `2025.924.154138`。 |
| 指定主程序 | `build_sunshine.sh` 的打包元数据区保留 `export MAIN_BIN=sunshine`。 | 沿用原脚本的主程序声明和系统入口 `/usr/bin/sunshine`。 |
