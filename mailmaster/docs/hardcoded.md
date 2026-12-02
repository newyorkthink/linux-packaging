# MailMaster 固定配置依据

| 配置 | 依据及用途 |
| --- | --- |
| 构建基线：Ubuntu 24.04（`ubuntu-24.04`） | 与本仓库 `linuxdeploy` 应用一致的 glibc 2.39 基线，贴近官方 DEB 面向的 Ubuntu 环境。 |
| AUR 包 `mailmaster`，主 DEB 选择规则 `mailmaster-{version}.deb` | [AUR .SRCINFO](https://github.com/archlinux/aur/blob/28daf15d8ff9c1efe75dbe2edd1e0673b3ffbe46/.SRCINFO)中的主包别名；版本、HTTPS 地址和 SHA-256 均动态取自当前配方。 |
| `AppDir/opt/mailmaster` | 官方 DEB 解包后的原始目录布局，保持 CEF、Qt 5 插件、库与资源相对路径。 |
| `libnss_wrapper.so`、`libsasl2.so.2`、`patches/gconf-stub.c` → `libgconf-2.so.4` | Ubuntu 24.04 官方 `libnss-wrapper`、`libsasl2-2` 包及与 AUR 配方一致的最小 GConf 桩库（Ubuntu 24.04 已移除 `libgconf-2-4`）。 |
| `fcitx5-frontend-qt5`（`libfcitx5platforminputcontextplugin.so`） | 提供 Ubuntu 24.04 Qt 5 Fcitx5 输入法插件，运行时直接继承宿主输入法环境变量。 |
| 纯 `linuxdeploy`（无框架插件）、`NO_STRIP=1` | 核实包内二进制均不引用 GTK3，且自带完整私有 Qt 5.15.2；不挂框架插件避免拖入多余 GTK3/Adwaita 资源或冲突的系统 Qt 5.15.13 插件，同时保留私有库原始符号。 |
| `QT_QPA_PLATFORM=xcb`、`QT_XCB_GL_INTEGRATION=none`、`QT_PLUGIN_PATH`、`libqxcb.so`（含 `libxcb-*` / `libxkbcommon-x11`） | 沿用私有 Qt 5 与 XCB 运行配置，仅保留 `QT_PLUGIN_PATH` 避免平台插件重复扫描，并通过 `--deploy-deps-only` 补齐 `libqxcb.so` 依赖的 XCB/XKB 运行库。 |
| `--no-sandbox` | 沿用 CEF 在 AppImage 内的无沙箱启动参数。 |
| `zh_CN.utf8`（软链 `zh_CN.UTF-8`）、`LOCPATH`、`exec env LC_ALL=zh_CN.UTF-8 LANG=zh_CN.UTF-8 LANGUAGE=zh_CN:zh` | `linuxdeploy` 包内简体中文 locale 配置，在拉起主程序时覆盖宿主高优先级 `LC_ALL`。 |
| `libmastercore.so`、`QFileDialog::getOpenFileNames@Qt_5`、「选择附件」、`qtbase5-dev` | 在真实 DEB 中核对的附件调用导入符号；Ubuntu 24.04 `qtbase5-dev` 提供 Qt 5 头文件用于编译兼容层并链接包内自带 Qt 5 库。 |
| `libmastercore.so`、`cef_string_utf16_to_utf8`、`libmailmaster-oauth.so` | 在真实 DEB 中核对的 CEF URL 转换符号；用于将 `http://localhost/?iss=...&code=...` 原地规范为 `http://localhost/?code=...`，解决 Gmail 授权回跳 `ERR_CONNECTION_REFUSED`。 |
| `dist/mailmaster.AppImage`、`dist/version.txt` | 沿用现有 workflow、Release 资产名与版本元数据路径。 |
