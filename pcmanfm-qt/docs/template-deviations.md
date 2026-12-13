# PCManFM-Qt 模板差异说明

本脚本以 [qt-installed.sh](../../Templates/quick-sharun/qt-installed.sh) 为底稿，对应 Arch 官方 Qt 6 原生程序系统入口路线。经检索 `pkgforge-dev` 组织，未发现独立 `pcmanfm-qt` 仓库。

| 阶段 | 差异内容 | 原因 |
| --- | --- | --- |
| 依赖安装 | 安装 `pcmanfm-qt`、`fcitx5-qt`、`qt6ct`、`kvantum`、`lxqt-qtplugin`、`qt6-svg`、`qt6-translations`、`gvfs`、`breeze-icons`、`lxqt-menu-data`、`appimage-thumbnailer`。 | 按仓库 Qt 6 规范提供输入法与主题插件；补齐 Qt 6 简体中文翻译、GVFS 客户端模块、`breeze` 图标主题、SVG 渲染、LXQt 菜单数据及 AppImage 缩略图器。 |
| 图标定位 | 动态定位 `pcmanfm-qt.svg` 或 `breeze` 的 `system-file-manager.svg`。 | 避免不同打包版本图标路径变动导致构建失败。 |
| 元数据与路径映射 | 增加 `MAIN_BIN="pcmanfm-qt"`、`DEPLOY_QT=1` 与 `PATH_MAPPING`（仅映射 `/usr/share/pcmanfm-qt/translations`、`/usr/share/libfm-qt6/translations` 和 `/usr/share/Kvantum`）。 | 同次收集多个目标需固定主入口并部署 Qt 6；`pcmanfm-qt` 与 `libfm-qt6` 使用 UTF-16 硬编码翻译路径，`quick-sharun` 仅改写 ASCII 路径，且 Kvantum 按系统数据路径加载官方主题，需映射上述目录，不干预宿主机 `/usr/share` 浏览。 |
| 资源收集 | 初次调用 quick-sharun 时传入 `/usr/bin/pcmanfm-qt`、`/usr/bin/appimage-thumbnailer`、`/usr/lib/gio/modules/libgvfsdbus.so`、`/usr/share/pcmanfm-qt` 和 `/usr/share/libfm-qt6`。 | 在收集阶段同时部署应用数据、缩略图器及 GVFS 客户端 GIO 模块与其依赖 `libgvfscommon.so`。 |
| 中文语言与字体兜底 | 按模板生成包内 `zh_CN.utf8` locale 并写入 `.env`；核验应用与 `libfm-qt6` 中文 `.qm`，补入 `qt_zh_CN.qm` 与 `qtbase_zh_CN.qm`，并在 `AppDir/bin/qt.conf` 与 `AppDir/shared/bin/qt.conf` 补齐 `Translations` 项；核验包内 `wqy-microhei.ttc` 并写入 `AppDir/etc/fonts/pcmanfm-qt-fonts.conf`（先包含宿主机 `/etc/fonts/fonts.conf`，再以相对路径追加 `../../share/fonts`）。 | 运行环境无需安装中文语言包、生成系统 locale 或额外安装中文字体，同时保持宿主原有字体优先；`AppDir/shared/bin/qt.conf` 供实际执行的 `shared/bin/pcmanfm-qt` 定位包内 Qt 6 标准按钮翻译。 |
| 图标、官方深色主题、GVFS 与缩略图 | 随包原样复制官方 `breeze`/`breeze-dark`/`hicolor`、`/usr/share/mime` 和官方 `kvantum` 软件包自带的 `KvArcDark` 主题，写入默认 `FallbackIconThemeName=breeze-dark`、仅含 `theme=KvArcDark` 的 `AppDir/etc/xdg/Kvantum/kvantum.kvconfig` 及相对命令名的 `appimage-thumbnailer.thumbnailer`，并刷新包内 GIO 模块缓存。`90-pcmanfm-qt-runtime.hook` 将 `$APPDIR/share` 放在 `XDG_DATA_DIRS` 首位、将 `$APPDIR/etc/xdg` 追加到 `XDG_CONFIG_DIRS` 末尾，按需导出 `FONTCONFIG_FILE`，固定 `GIO_MODULE_DIR` 指向包内模块目录，并在外部未指定 `QT_QPA_PLATFORMTHEME` 时按 `~/.config/qt6ct/qt6ct.conf` 是否存在自动沿用 `qt6ct` 或启用官方 `QT_STYLE_OVERRIDE=kvantum`。 | 全程只用官方已有主题与图标包，不手写颜色；宿主机继续沿用已有 `qt6ct` 深色配置，未配置 `qt6ct` 的精简桌面默认使用官方 `KvArcDark` 深色外观且不改动用户 `~/.config/`；支持在装有系统 `gvfs` 的环境连接回收站与虚拟位置，并让 `libfm-qt` 从包内查找缩略图器。 |
| 48px 目录 MIME 图标 | 仅在包内主题缺少目标条目、现有图标和索引匹配时，按 [KDE 上游提交](https://github.com/KDE/breeze-icons/commit/7e5fae7934ff14d73702c074da2926b9b4c08dbc) 补入 `mimetypes/48/inode-directory.svg` 软链接与索引，并移除对应的旧图标缓存。 | 兼容尚未包含该尺寸图标的 Breeze 和 Breeze Dark。已有上游图标的主题自动跳过。 |
| Applications 与应用选择器 | 从 `lxqt-menu-data` 收录 `lxqt-applications-fm.menu`、`lxqt-applications.menu` 和 LXQt `.directory` 分类定义。 | libfm-qt 通过现有 XDG 路径查找菜单和分类，供侧栏 Applications 和“打开方式 → 其他应用程序”使用。 |
