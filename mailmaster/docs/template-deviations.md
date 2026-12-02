# MailMaster 模板差异

MailMaster 是自带私有 Qt 5 和 CEF 的官方 DEB 程序，当前按 [linuxdeploy 规范](../../linuxdeploy_projects.md)与 [固定注释标准](../../Docs/linuxdeploy-comments.md)在 Ubuntu 24.04 原生构建环境打包，以 [GTK DEB 模板](../../Templates/appimage/linuxdeploy-gtk-deb.sh)为结构参考，采用专用构建流程，不新增第 14 份标准模板。

## 来源与版本

[AUR 的 .SRCINFO](https://github.com/archlinux/aur/blob/28daf15d8ff9c1efe75dbe2edd1e0673b3ffbe46/.SRCINFO)同时列出主 DEB 及附加来源，[PKGBUILD](https://github.com/archlinux/aur/blob/28daf15d8ff9c1efe75dbe2edd1e0673b3ffbe46/PKGBUILD)给出原配方处理。正式构建通过 `Common/aur/download_deb_source.sh` 动态读取 AUR 当前配方，按 `mailmaster-{version}.deb` 精确选择并校验官方主 DEB，再通过 `Common/archive/extract_archive.sh` 按原始 `opt/mailmaster` 布局解包到 `AppDir`。已检索 `pkgforge-dev`，未找到对应 MailMaster 打包项目。

## 专属处理

| 分区 | 处理 | 原因及适用范围 |
| --- | --- | --- |
| 下载并准备应用 | 使用 `Common/aur/download_deb_source.sh` 配合 `--source-filename 'mailmaster-{version}.deb'` 下载并校验主 DEB，再由 `Common/archive/extract_archive.sh` 解包至 `AppDir/opt/mailmaster`。 | AUR `mailmaster` 配方包含多份来源且使用 `source` 组，需按文件名唯一选择官方主 DEB 并保持 `opt/mailmaster` 原始相对布局。 |
| 准备桌面资源和运行库 | 从 Ubuntu 24.04 安装的 `libnss-wrapper`、`libsasl2-2` 复制对应库，并编译 `patches/gconf-stub.c` 为 `libgconf-2.so.4` 放入 `opt/mailmaster/lib/`。 | 满足 MailMaster 的运行时库依赖；Ubuntu 24.04 已移除 `libgconf-2-4`，使用与 AUR 配方一致的最小桩库。 |
| 准备桌面资源和运行库 | 停用 `xcbglintegrations/*.so` 与旧版 `libfcitxplatforminputcontextplugin.so`，放入 Ubuntu 24.04 `fcitx5-frontend-qt5` 的 Qt 5 插件。 | 沿用已验证的 XCB 与中文输入兼容处理；官方 DEB 内 `chrome-sandbox` 本身无 setuid 位，封装阶段已由公共入口统一清理特殊权限位。 |
| 准备桌面资源和运行库 | 调用 `Common/linuxdeploy/copy_nss_runtime.sh "$APPDIR/usr/lib" --with-nspr`、`Common/apt/download_and_extract_packages.sh`（图标/主题）与 `Common/linuxdeploy/prepare_locale.sh`（`zh_CN.utf8` 并软链 `zh_CN.UTF-8`）。 | 补齐 CEF 所需的同构建环境 NSS/NSPR 模块、GTK 主题资源与包内简体中文 locale。 |
| 准备桌面资源和运行库 | 复用官方 DEB 内置的 `usr/share/applications/mailmaster.desktop`，就地修正 `Exec`、`Icon`、`Keywords` 并补齐 `Categories`、`StartupWMClass`；从 `opt/mailmaster/logo.ico` 选取最高分辨率帧转为 256×256 `mailmaster.png`。 | 官方主 DEB 自带的 desktop 指向 `/opt/mailmaster/launch.sh` 与 `/opt/mailmaster/logo.ico` 且缺少 `Categories`、`StartupWMClass` 及 `Keywords` 末尾分号；包内仅提供 `.ico` 图标，需转换为 PNG 供 `linuxdeploy`/`appimagetool` 使用。 |
| 准备桌面资源和运行库 | 调用 `patches/prepare_attachment_dialog.sh "$APP_ROOT" "$SOURCE_DIR"`。 | 编译附件选择器起始目录兼容层并仅重定向 `libmastercore.so` 的 `QFileDialog::getOpenFileNames@Qt_5` 导入，兼容 `opt/mailmaster` 工作目录。 |
| 准备 AppRun | 按模板顺序导出基础搜索路径与 GTK 环境变量后，补充 `APPDIR`、`LOCPATH`、主题隔离、`QT_QPA_PLATFORM=xcb`、`QT_XCB_GL_INTEGRATION=none` 与 `QT_PLUGIN_PATH`，切入 `opt/mailmaster` 后通过 `exec env LC_ALL=zh_CN.UTF-8 LANG=zh_CN.UTF-8 LANGUAGE=zh_CN:zh` 带 `--no-sandbox` 启动主程序。 | 维持 MailMaster 私有 Qt 5 / CEF 相对路径、包内简体中文 locale 优先级与附件补丁工作目录判定，避免重复设置 `QT_QPA_PLATFORM_PLUGIN_PATH` 或强制覆盖宿主输入法变量。 |
| 核心打包 / 整理产物 | 先以干净 `LD_LIBRARY_PATH` 执行 `linuxdeploy --plugin gtk --output appimage` 部署 GTK3 资源与入口，再以私有库路径优先单行调用 `linuxdeploy --deploy-deps-only` 收集主程序、`libmastercore.so`、`libcef.so`、`plugins/platforms/libqxcb.so`、Qt 5 Fcitx5 模块与 PulseAudio 库依赖，最后清理 `$APPDIR/usr/lib/` 中与 `opt/mailmaster` 重复的私有库。 | 避免 `linuxdeploy-plugin-qt` 覆盖应用自带私有 Qt 5，补齐 `libqxcb.so` 依赖的 XCB/XKB 运行库，同时消除 `libcef.so`、`libQt5*.so.5`、`libicu*.so.56` 等私有库被重复打包进 `usr/lib/` 造成的体积膨胀。 |

原 `quick-sharun` 版脚本暂存为 `build_mailmaster_old.sh`（不参与 CI）。固定值依据见[固定配置依据](./hardcoded.md)，Google 授权排查记录见[Google 授权回跳排查记录](./google-oauth-callback.md)。
