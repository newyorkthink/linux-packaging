# MailMaster 模板差异

MailMaster 是自带私有 Qt 5.15.2 和 CEF 87 的官方 DEB 程序（经 `readelf -d` 与 `strings` 全量核对，包内所有二进制与插件均不链接也不动态加载 GTK3）。当前按 [linuxdeploy 规范](../../linuxdeploy_projects.md)与 [固定注释标准](../../Docs/linuxdeploy-comments.md)在 Ubuntu 24.04 原生构建环境采用**纯 `linuxdeploy`（无 GTK/Qt 框架插件）**专用构建流程，不新增第 14 份标准模板。

## 来源与版本

[AUR 的 .SRCINFO](https://github.com/archlinux/aur/blob/28daf15d8ff9c1efe75dbe2edd1e0673b3ffbe46/.SRCINFO)同时列出主 DEB 及附加来源，[PKGBUILD](https://github.com/archlinux/aur/blob/28daf15d8ff9c1efe75dbe2edd1e0673b3ffbe46/PKGBUILD)给出原配方处理。正式构建通过 `Common/aur/download_deb_source.sh` 动态读取 AUR 当前配方，按 `mailmaster-{version}.deb` 精确选择并校验官方主 DEB，再通过 `Common/archive/extract_archive.sh` 按原始 `opt/mailmaster` 布局解包到 `AppDir`。已检索 `pkgforge-dev`，未找到对应 MailMaster 打包项目。

## 专属处理

| 分区 | 处理 | 原因及适用范围 |
| --- | --- | --- |
| 下载打包工具 | 调用 `Common/linuxdeploy/prepare_linuxdeploy_tools.sh "$TOOLS_DIR" "" "$INTERMEDIATE_APPIMAGE" "$RUNTIME_FILE"`，不挂 GTK 或 Qt 框架插件。 | MailMaster 不使用 GTK3，且官方 DEB 已自带完整私有 Qt 5.15.2 与 `opt/mailmaster/plugins/`；不挂 GTK 插件可避免拖入无用的 GTK3 / Adwaita 资源，不挂 Qt 插件可避免引入构建机 Qt 5.15.13 系统插件及私有 ABI 冲突。 |
| 下载并准备应用 | 使用 `Common/aur/download_deb_source.sh` 配合 `--source-filename 'mailmaster-{version}.deb'` 下载并校验主 DEB，再由 `Common/archive/extract_archive.sh` 解包至 `AppDir/opt/mailmaster`。 | AUR `mailmaster` 配方包含多份来源且使用 `source` 组，需按文件名唯一选择官方主 DEB 并保持 `opt/mailmaster` 原始相对布局。 |
| 准备桌面资源和运行库 | 从 Ubuntu 24.04 安装的 `libnss-wrapper`、`libsasl2-2` 复制对应库，并编译 `patches/gconf-stub.c` 为 `libgconf-2.so.4` 放入 `opt/mailmaster/lib/`。 | 满足 `libmastercore.so` 的直接 `NEEDED` 运行时依赖；Ubuntu 24.04 已移除 `libgconf-2-4`，使用与 AUR 配方一致的最小桩库。 |
| 准备桌面资源和运行库 | 将 `xcbglintegrations/*.so` 与旧版 `libfcitxplatforminputcontextplugin.so` 改名为 `.disabled` 停用，放入 Ubuntu 24.04 `fcitx5-frontend-qt5` 的 Qt 5 插件。 | 避免旧版 Fcitx 4 插件与 Fcitx5 冲突及 XCB GL 集成渲染异常；Qt 仅加载 `.so` 后缀，三个 `.disabled` 文件共约 `400 KB` 且不影响运行；官方 DEB 内 `chrome-sandbox` 本身无 setuid 位，封装阶段已由公共入口统一清理特殊权限位。 |
| 准备桌面资源和运行库 | 调用 `patches/prepare_attachment_dialog.sh "$APP_ROOT" "$SOURCE_DIR"` 与 `patches/prepare_oauth_callback.sh "$APP_ROOT" "$SOURCE_DIR"`。 | 前者修正「选择附件」默认落入包内工作目录问题；后者仅重定向 `libmastercore.so` 的 `cef_string_utf16_to_utf8` 导入，将 Google RFC 9207 前置 `iss=` 后的 `http://localhost/?...&code=...` 原地规范为 `http://localhost/?code=...`，修复授权后 `ERR_CONNECTION_REFUSED`（详见证据记录 [google-oauth-callback.md](./google-oauth-callback.md)）。 |
| 准备桌面资源和运行库 | 调用 `Common/linuxdeploy/copy_nss_runtime.sh "$APPDIR/usr/lib" --with-nspr` 与 `Common/linuxdeploy/prepare_locale.sh`（`zh_CN.utf8` 并软链 `zh_CN.UTF-8`）。 | 补齐 CEF 所需的同构建环境 NSS/NSPR 模块与包内简体中文 locale。 |
| 准备桌面资源和运行库 | 复用官方 DEB 内置的 `usr/share/applications/mailmaster.desktop`，就地修正 `Exec`、`Icon`、`Keywords` 并补齐 `Categories`、`StartupWMClass`；从 `opt/mailmaster/logo.ico` 选取最高分辨率帧转为 256×256 `mailmaster.png`。 | 官方主 DEB 自带的 desktop 指向 `/opt/mailmaster/launch.sh` 与 `/opt/mailmaster/logo.ico` 且缺少 `Categories`、`StartupWMClass` 及 `Keywords` 末尾分号；包内仅提供 `.ico` 图标，需转换为 PNG 供 `linuxdeploy`/`appimagetool` 使用。 |
| 准备 AppRun | 导出基础搜索路径（不含多余的 GTK 环境变量）后，补充 `APPDIR`、`LOCPATH`、主题隔离、`QT_QPA_PLATFORM=xcb`、`QT_XCB_GL_INTEGRATION=none` 与 `QT_PLUGIN_PATH`，切入 `opt/mailmaster` 后通过 `exec env LC_ALL=zh_CN.UTF-8 LANG=zh_CN.UTF-8 LANGUAGE=zh_CN:zh` 带 `--no-sandbox` 启动主程序。 | 维持 MailMaster 私有 Qt 5 / CEF 相对路径、包内简体中文 locale 优先级与附件补丁工作目录判定，避免重复设置 `QT_QPA_PLATFORM_PLUGIN_PATH` 或强制覆盖宿主输入法变量。 |
| 核心打包 / 整理产物 | 在 `核心打包` 阶段以 `NO_STRIP=1` 与私有库优先 `LD_LIBRARY_PATH` 单行调用一次 `linuxdeploy --appdir AppDir ... --deploy-deps-only ... --output appimage`（全脚本共 2 次 `linuxdeploy`），收集主程序、`libmastercore.so`、`libcef.so`、`plugins/platforms/libqxcb.so`、Qt 5 Fcitx5 模块与 PulseAudio 依赖；随后在 `整理产物` 清理 `$APPDIR/usr/lib/` 中与 `opt/mailmaster` 重复的私有库并封装。 | 补齐 `libqxcb.so` 依赖的 XCB/XKB 运行库与 `libcef.so` 依赖的 ATK/Pango/X11 运行库，同时消除 `libcef.so`、`libQt5*.so.5`、`libicu*.so.56` 等私有库被重复打包进 `usr/lib/` 造成的体积膨胀。 |

固定值依据见[固定配置依据](./hardcoded.md)，Google 授权排查记录见[Google 授权回跳排查记录](./google-oauth-callback.md)。
