# Trae 模板差异说明

## 模板选用与归类

Trae 按 Electron 应用的[直接下载安装包](../../Docs/packaging-classification.md#直接下载安装包)路线打包。初始化、工作区、quick-sharun 封装及产物保存沿用 [electron-deb.sh](../../Templates/quick-sharun/electron-deb.sh) 的公共阶段，应用来源为带摘要的官方 tar 包。

## 上游参考复核

- 2026-11-29 在 `pkgforge-dev` 检索 `trae`，未找到对应打包仓库。[上游打包参考索引](../../Docs/upstream-packaging-index.md)的仓库和构建代码两列留空。
- AUR `trae` 使用中国站官方 x64 tar 包并提供 BLAKE2b-512 摘要。AUR `trae-bin` 对应国际站 DEB。见 [`trae` 配方](https://github.com/archlinux/aur/blob/c4b4e41cca170158a3fb4700e9b894d8db8116a9/PKGBUILD#L17-L41)和 [`trae-bin` 来源元数据](https://github.com/archlinux/aur/blob/d6aa70a59e64285210e5cd2cd6dfe316c0d92db8/.SRCINFO#L1-L21)。
- DEB 样本的 `package.json` 和 `product.json` 中的 `version` 都是 VS Code 底座版本 `1.107.1`，Trae 应用版本另外记录在 `product.json` 的 `appVersion` 中。本次 tar 构建以同次 AUR 下载的 `PACKAGE_VERSION` 为准。

## 与 `electron-deb.sh` 的差异项

| 差异项 | 当前处理 | 原因与影响 |
| --- | --- | --- |
| 下载入口和归档格式 | `Common/aur/download_tar_source.sh` 下载并校验官方 x64 tar 包，同时写入 `work/source.env`。 | 从同一份 AUR 元数据取得地址、摘要和版本。 |
| 目录布局 | 在 `work/unpacked` 的顶层或一级子目录定位 `trae`，再将其所在目录复制到 `AppDir/bin/`。 | 保留主程序和相邻 Electron 资源的结构。 |
| `chrome-sandbox` 权限 | 文件存在时设为 `0755`。 | 清除解包后可能保留的 setuid 位。 |
| C++ 运行库 | 从 AppDir 中移除 `ckg/binary/` 自带的 `libstdc++.so.6` 和 `libgcc_s.so.1`。 | 沿用 AUR 的处理，避免与系统 `gcc-libs` 冲突。 |
| 桌面入口和图标 | 复制 AUR 安装的桌面文件到 `work/trae.desktop`，保留 `Exec=trae %U` 和 `X-AppImage-Version`。图标使用 `/usr/share/icons/hicolor/512x512/apps/trae.png`，窗口类名使用 `Trae`。 | 桌面文件的修改在构建工作区进行。路径和大小写按 [AUR 配方](https://github.com/archlinux/aur/blob/c4b4e41cca170158a3fb4700e9b894d8db8116a9/PKGBUILD#L34-L41)和[桌面文件](https://github.com/archlinux/aur/blob/c4b4e41cca170158a3fb4700e9b894d8db8116a9/trae.desktop#L5-L9)设置。 |
| 版本来源 | 将 `PACKAGE_VERSION` 写入 `work/source-version.txt`，用公共入口读取并核对已安装 AUR 包的版本。 | 确保产物版本、桌面资源和解包内容对应同一版本。 |
| 运行依赖 | 沿用 GTK、OpenGL、Vulkan、PipeWire 部署选项。显式传入 `hostname`、ZeroMQ、NSS、PKCS#11 及 IBus 和 Fcitx5 GTK 3 输入模块。 | 保留应用运行依赖并补齐 Fcitx5 输入支持。 |
| 构建期动态库路径 | quick-sharun 扫描时将包内 `libsscronet.so` 所在目录加入 `LD_LIBRARY_PATH`。 | 顶层 `libaha_net.so` 依赖 `libsscronet.so`。该路径只用于构建阶段。 |
