# Free Download Manager 专用打包流程与模板差异

## 采用专用流程的原因

已核对官方 DEB `6.36.0.7128`（`amd64`）。包内的 `opt/freedownloadmanager/` 同时包含主程序 `fdm`、FDM 下载模块和支撑库、私有 Qt 6／ICU 73／OpenSSL 运行库，以及 `plugins/`、`qml/`、`qt.conf` 和 `translations/`。该包的 SHA-256 与官方下载页和 AUR 配方一致。见[官方下载页](https://www.freedownloadmanager.org/download.htm)和 [AUR 配方](https://github.com/archlinux/aur/blob/e8954bb84f96f2b572a1d393a281b42446b51927/PKGBUILD#L4-L13)。

[`qt-deb.sh`](../../Templates/quick-sharun/qt-deb.sh) 会将整个程序目录复制到 `AppDir/bin/`。FDM 的已验证打包结构要求优先使用系统 Qt 6 和 OpenSSL，并由 quick-sharun 按文件收集 FDM 自有库。构建因此只暂存主程序，再按实际部署位置恢复下载模块和翻译的相对路径。公共阶段沿用模板结构和[固定注释](../../Docs/quick-sharun-comments.md)，按[专用打包流程](../../Docs/packaging-classification.md#专用打包流程)维护。

AUR `freedownloadmanager` 使用滚动地址 `/6/latest/freedownloadmanager.deb`，以 `freedownloadmanager-${pkgver}-amd64.deb` 作为来源文件名。安装和独立下载均可通过 `--wayback` 回退到同一地址的存档，两条路径都须通过 AUR 配方记录的摘要校验。见[来源元数据](https://github.com/archlinux/aur/blob/e8954bb84f96f2b572a1d393a281b42446b51927/.SRCINFO#L3-L14)。

## 上游参考复核

2026-11-29 在 `pkgforge-dev` 检索 `freedownloadmanager`、`fdm` 和完整产品名，未找到对应打包仓库。[上游打包参考索引](../../Docs/upstream-packaging-index.md)的仓库和构建代码两列留空。

## 公共阶段对齐

| 阶段 | 当前处理 | 依据与影响 |
| --- | --- | --- |
| 初始化与目录 | 启用 Bash 严格模式，进入脚本目录，用 `Common/build/prepare_x86_64_workspace.sh` 准备 `AppDir`、`dist` 和 `work`。 | 由公共入口核对 x86_64 架构并清理旧构建目录。 |
| 安装与依赖 | 先执行 `Common/arch/install_packages.sh --base`，再通过 `--aur-deb` 校验来源并安装 AUR 包及运行依赖。 | 取代原先跳过来源完整性检查的安装方式。共享构建环境提供 Xvfb，应用脚本移除重复安装的 `xorg-server*`。 |
| 独立下载与解包 | `Common/aur/download_deb_source.sh` 下载并校验官方 DEB，`Common/archive/extract_archive.sh` 将其解包到 `work/unpacked`。 | 下载的 DEB 提供主程序、自有库与翻译，已安装包提供桌面入口及图标。 |
| 版本与封装 | 公共入口读取并核对 DEB 和已安装包的版本。quick-sharun 封装后，由 `Common/build/save_appimage_version.sh` 保存版本。 | 核对 AppImage 非空，设置 `0755` 权限并写入 `dist/version.txt`。 |

## 保留的专属处理

| 处理 | 代码位置 | 保留原因与影响 |
| --- | --- | --- |
| 暂存主程序 | `build_freedownloadmanager.sh` 仅将解包目录中的 `fdm` 放入 `AppDir/bin/`。 | 避免将上游私有 Qt 6、ICU、插件和 QML 整目录带入程序目录。 |
| 优先扫描系统库 | `quick-sharun` 调用中的 `LD_LIBRARY_PATH` 以 `/usr/lib` 开头。 | FDM 自有库作为文件参数传入，包括 `libdownloads*.so*`、`liblogger.so*`、`libvmsclshared.so*`、`libquazip.so*`。同时显式传入 Qt 6 输入法、网络状态后端及 NSS／PKCS#11 组件。 |
| 恢复模块和翻译路径 | 在部署后设置 `AppDir/bin/lib` 和 `AppDir/bin/translations` 的相对链接。 | FDM 通过实际启动入口旁的 `lib/` 查找下载模块，两个入口共用同一份上游翻译。 |
| 部署选项 | 沿用 Qt、GTK、OpenGL、Vulkan、PipeWire、locale 和窗口类名设置。 | 延续 [`3a95799` 稳定基准](../README.md#稳定基准)的运行行为和宿主机边界。 |
