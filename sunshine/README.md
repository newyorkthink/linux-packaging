# Sunshine AppImage

## 用途与产物

本仓库从归档 Release `original-package-archive` 取用官方 Arch 包 `sunshine-2025.924.154138.pkg.tar.zst`，生成 `sunshine.AppImage`。构建版本固定为 `2025.924.154138`，不随 AUR `sunshine-bin` 或上游最新版自动更新。

## 技术栈与打包方式

Sunshine 是原生串流主机程序。`arch-native.sh` 模板用于直接安装系统软件仓库中的软件包，Sunshine 需要先下载归档中的固定版本，再校验并安装本地包，因此采用[专用打包流程](../Docs/packaging-classification.md#专用打包流程)。脚本通过公共入口安装音视频、VA-API、Vulkan、PipeWire 和 X11 等依赖，校验归档包的 SHA-256 及 `.PKGINFO`，随后用 `quick-sharun` 收集 `/usr/bin/sunshine` 及其运行依赖并封装。各阶段的实现见[模板差异](./docs/template-deviations.md)。

## 版本元数据

构建通过 `Common/build/read_app_version.sh` 从实际安装的 `sunshine` 包读取上游版本，去掉 Arch epoch 和 pkgrel。AppImage 生成后，`Common/build/save_appimage_version.sh` 将版本写入 `dist/version.txt`。GitHub Actions 使用 `SOFTWARE_KEY=sunshine` 更新统一版本清单。

## NVIDIA 本地更新注意事项

Sunshine 的 Linux 版本可能随 CUDA 或 NVENC 依赖升级提高 NVIDIA 驱动的最低版本要求。驱动版本低于目标版本的要求时，NVENC 编码器可能初始化失败，影响串流。

需要升级仓库构建版本时，先核对目标版本的驱动要求，再手动更新归档包、版本号和对应的 SHA-256。

## 运行

在 Linux 终端进入 AppImage 所在目录后执行。

```bash
# 启动 Sunshine。
./sunshine.AppImage
```

## 变更记录

### 2026-11-29：按专用流程整理构建脚本并删除备用入口

- 将固定版本的下载来源改为本仓库的 `original-package-archive`，沿用官方 SHA-256。用公共本地包入口核对包名、架构和版本后安装。
- 按 `arch-native.sh` 对齐公共阶段，统一使用依赖安装、工作区准备、版本读取和产物版本保存入口。
- 将 Sunshine 登记为专用打包项目，删除未接入 CI 的 `build_sunshine_latest.sh`。

### 2026-09-17：固定 Sunshine 2025.924.154138 官方包

构建脚本从 Sunshine 官方 Release `v2025.924.154138` 直接下载 `sunshine.pkg.tar.zst`，按官方 SHA-256 校验后安装。此后 Sunshine 的版本由指定的官方包决定。

### 2026-09-17：补充 NVIDIA 本地更新兼容性说明

使用 NVIDIA 显卡的主机更新 Sunshine 前，先核对当前驱动是否满足目标版本的 CUDA 和 NVENC 要求。驱动版本不足时，保留已验证可用的 Sunshine 版本。

### 2026-09-16：接入统一软件版本元数据

仅增加版本元数据，不改变现有 Sunshine 运行依赖、硬件加速或 quick-sharun 打包范围。
