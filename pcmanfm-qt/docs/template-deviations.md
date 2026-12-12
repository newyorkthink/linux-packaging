# PCManFM-Qt 模板差异说明

本脚本以 [arch-native.sh](../../Templates/quick-sharun/arch-native.sh) 为底稿，对应 Arch 官方 Qt 6 原生程序系统入口路线。经检索 `pkgforge-dev` 组织，未发现独立 `pcmanfm-qt` 仓库。

| 阶段 | 差异内容 | 原因 |
| --- | --- | --- |
| 依赖安装 | 安装 `pcmanfm-qt`、`fcitx5-qt`、`qt6ct`、`kvantum`、`lxqt-qtplugin`、`qt6-svg`、`breeze-icons`、`lxqt-menu-data`、`appimage-thumbnailer`。 | 按仓库 Qt 6 规范提供输入法与主题插件；补齐 `breeze` 图标主题、SVG 渲染及 AppImage 缩略图器。 |
| 图标定位 | 动态定位 `pcmanfm-qt.svg` 或 `breeze` 的 `system-file-manager.svg`。 | 避免不同打包版本图标路径变动导致构建失败。 |
| 元数据 | 增加 `MAIN_BIN="pcmanfm-qt"` 与 `DEPLOY_QT=1`。 | 同次收集了 `pcmanfm-qt` 和 `appimage-thumbnailer` 两个可执行文件，需显式固定启动主入口并部署 Qt 6 运行时。 |
| 语言环境 | 不生成包内中文 locale，不强制设置 `LANG`/`LANGUAGE`。 | 按需求保持宿主默认语言环境，同时保留 Qt 6 Fcitx5/IBus 输入上下文支持。 |
| 资源收集 | 初次调用 quick-sharun 时传入 `/usr/share/pcmanfm-qt` 和 `/usr/share/libfm-qt6`。 | 在收集阶段同时部署应用数据，并由 quick-sharun 处理程序内的数据路径。 |
| 图标、深色主题与缩略图 | 随包复制 `breeze`/`breeze-dark`/`hicolor`、`/usr/share/mime`，写入默认 `FallbackIconThemeName=breeze` 与相对命令名的 `appimage-thumbnailer.thumbnailer`，并在 `90-pcmanfm-qt-runtime.hook` 中将 `$APPDIR/share` 放在 `XDG_DATA_DIRS` 首位、将 `$APPDIR/etc/xdg` 追加到 `XDG_CONFIG_DIRS` 末尾，按需默认启用 `QT_QPA_PLATFORMTHEME=qt6ct`。 | 为 Qt 提供深色图标资源和用户已配置的调色板，保留现有配置优先级，并让 `libfm-qt` 继续从包内查找缩略图器。 |
| 48px 目录 MIME 图标 | 仅在包内主题缺少目标条目、现有图标和索引匹配时，按 [KDE 上游提交](https://github.com/KDE/breeze-icons/commit/7e5fae7934ff14d73702c074da2926b9b4c08dbc) 补入 `mimetypes/48/inode-directory.svg` 软链接与索引，并移除对应的旧图标缓存。 | 兼容尚未包含该尺寸图标的 Breeze 和 Breeze Dark。已有上游图标的主题自动跳过。 |
| Applications 与应用选择器 | 从 `lxqt-menu-data` 收录 `lxqt-applications-fm.menu`、`lxqt-applications.menu` 和 LXQt `.directory` 分类定义。 | libfm-qt 通过现有 XDG 路径查找菜单和分类，供侧栏 Applications 和“打开方式 → 其他应用程序”使用。 |
