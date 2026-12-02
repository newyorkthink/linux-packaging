# MailMaster 固定配置依据

| 配置 | 依据及用途 |
| --- | --- |
| 构建基线：Ubuntu 24.04（`ubuntu-24.04`） | 与本仓库 `linuxdeploy`（GTK3）应用一致的 glibc 2.39 基线，贴近官方 DEB 面向的 Ubuntu 环境。 |
| AUR 包 `mailmaster`，主 DEB 选择规则 `mailmaster-{version}.deb` | [AUR .SRCINFO](https://github.com/archlinux/aur/blob/28daf15d8ff9c1efe75dbe2edd1e0673b3ffbe46/.SRCINFO)中的主包别名；版本、HTTPS 地址和 SHA-256 均动态取自当前配方。 |
| `AppDir/opt/mailmaster` | 官方 DEB 解包后的原始目录布局，保持 CEF、Qt 5 插件、库与资源相对路径。 |
| `libnss_wrapper.so`、`libsasl2.so.2`、`patches/gconf-stub.c` → `libgconf-2.so.4` | Ubuntu 24.04 官方 `libnss-wrapper`、`libsasl2-2` 包及与 AUR 配方一致的最小 GConf 桩库（Ubuntu 24.04 已移除 `libgconf-2-4`）。 |
| `fcitx5-frontend-qt5`（`libfcitx5platforminputcontextplugin.so`）与 `QT_IM_MODULE` 默认 `ibus` | 提供 Ubuntu 24.04 Qt 5 Fcitx5 输入法插件并保留原 IBus 默认值。 |
| `DEPLOY_GTK_VERSION=3`、`NO_STRIP=1`、`--plugin gtk` | CEF 依赖 GTK3；保留私有运行库符号，避免 Qt 插件覆盖应用自带私有 Qt 5。 |
| `QT_QPA_PLATFORM=xcb`、`QT_XCB_GL_INTEGRATION=none`、`QT_PLUGIN_PATH`、`QT_QPA_PLATFORM_PLUGIN_PATH` | 沿用原 AUR 与既有 AppImage 已验证的私有 Qt 5 与 XCB 运行配置。 |
| `--no-sandbox`、`chrome-sandbox` 权限 `0755` | 沿用原 AppImage 的 CEF 启动参数与权限设置。 |
| `zh_CN.utf8`（软链 `zh_CN.UTF-8`）、`LANG=zh_CN.UTF-8`、`LANGUAGE=zh_CN:zh` | `linuxdeploy` 包内简体中文 locale 配置。 |
| `libmastercore.so`、`QFileDialog::getOpenFileNames@Qt_5`、「选择附件」、`qtbase5-dev` | 在真实 DEB 中核对的附件调用导入符号；Ubuntu 24.04 `qtbase5-dev` 提供 Qt 5 头文件用于编译兼容层并链接包内自带 Qt 5 库。 |
| `dist/mailmaster.AppImage`、`dist/version.txt` | 沿用现有 workflow、Release 资产名与版本元数据路径。 |
