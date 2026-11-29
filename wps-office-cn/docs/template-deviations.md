# WPS Office CN 专用打包流程与模板差异

## 采用专用流程的原因

WPS 使用自编译的 Kso Qt 及配套的 `libfcitxplatforminputcontextplugin.so`。发行版的 Qt 输入模块与这套 Qt 不兼容。把整份 `office6` 放进 `AppDir/bin/` 也曾导致 quick-sharun 移走主程序，成品随即退出。

现有 [qt-deb.sh](../../Templates/quick-sharun/qt-deb.sh) 和 [qt-installed.sh](../../Templates/quick-sharun/qt-installed.sh) 无法覆盖现有流程。WPS 先扫描 AUR 安装的 `/usr/lib/office6`，再将整份 `office6` 放入 `AppDir/opt/kingsoft/wps-office/office6`，补齐 XKB 库，并适配四个官方启动脚本。详见[应用修复记录](../README.md)和[专用打包分类](../../Docs/packaging-classification.md#专用打包流程)。

## 上游参考复核

- 2026-11-29 在 `pkgforge-dev` 检索 `wps`、`wps-office` 和 `wps-office-cn`，未找到对应打包仓库。[上游打包参考索引](../../Docs/upstream-packaging-index.md)的仓库和构建代码两列留空。
- AUR 的 `wps-office-cn` 和 `wps-office-mui-zh-cn` 由同一份配方从金山国内版 DEB 生成。配方将 `office6` 安装到 `/usr/lib/office6`，并将简体中文 MUI 拆为独立包。已核对 `amd64` DEB 的完整版本 `12.1.2.29183.AK.preread.sw`，其 SHA-256 与 AUR 配方一致。包内包含四个官方启动器、Kso Qt 和配套的 fcitx 输入模块。见[官方版本记录](https://www.wps.cn/product/wpslinuxlog)和 [AUR 配方](https://github.com/archlinux/aur/blob/a282e9106a879ba858fce314c6856a2fc8db84df/PKGBUILD)。
- `office6` 的包内位置沿用稳定基线，也与 [ivan-hc 的封装目录](https://github.com/ivan-hc/WPS-Office-appimage/blob/a2a5a66e7fc2508e876b9af9ddef9edfc7598532/wps-office.sh#L87-L104)一致。上游软件仍取自国内版 AUR 配方。

## 公共阶段

| 阶段 | 当前处理 |
| --- | --- |
| 工作区与依赖 | `prepare_x86_64_workspace.sh` 在安装前核对架构并准备 `AppDir`、`dist` 和 `work`。依赖走公共 Arch 安装入口，保留图形检查所需的 Xvfb 和 Xauth。 |
| 符号字体 | 通过公共 GitHub 下载和归档解包入口获取字体，只将原有的 6 个符号字体放进 AppImage。 |
| 版本与封装 | 公共版本入口读取已安装的 `wps-office-cn` 版本。quick-sharun 生成 `wps.AppImage`，原有启动检查通过后由公共入口写入 `dist/version.txt`。 |

## 保留的专属处理

| 处理 | 作用 |
| --- | --- |
| `office6` 布局与 `PATH_MAPPING` | 先扫描系统依赖，再完整复制 `office6`。将 AUR 和官方的绝对路径映射到包内对应位置。 |
| XKB 库 | 补入 `libxkbcommon-x11.so.0`、`libxkbcommon.so.0` 和 `libxcb-xkb.so.1`，供包内 `libqxcb.so` 加载。 |
| 四个官方启动器 | 修正 `gInstallPath`，继续使用 `LANGUAGE=zh_CN`、`unset GIO_LAUNCHED_DESKTOP_FILE`、`_wps_fix_env` 和 `awk -F "="`。桌面文件继续移除会影响 Rofi 启动的 `TryExec` 和 `DBusActivatable`。 |
| 字体与语言 hook | 沿用 `20-wps-fonts.hook`、`15-wps-language.hook` 和 `.env`。界面语言通过 `LANGUAGE` 设置，避免用 `LANG`、`LC_ALL` 或 `LOCPATH` 覆盖宿主语言环境。 |
| 图形启动检查 | 继续使用公共入口在隔离环境中运行 20 秒。传入绝对路径，使 WPS 切换工作目录后仍能使用同一组隔离目录。日志写入 `work/gui-smoke/smoke.log`。 |
