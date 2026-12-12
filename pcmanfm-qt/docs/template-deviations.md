# PCManFM-Qt 模板差异说明

本脚本以 [arch-native.sh](../../Templates/quick-sharun/arch-native.sh) 为底稿，对应 Arch 官方 Qt 6 原生程序系统入口路线。经检索 `pkgforge-dev` 组织，未发现独立 `pcmanfm-qt` 仓库。

| 阶段 | 差异内容 | 原因 |
| --- | --- | --- |
| 依赖安装 | 安装 `pcmanfm-qt`、`fcitx5-qt`、`qt6ct`、`kvantum`、`lxqt-qtplugin`、`qt6-svg`、`breeze-icons`、`appimage-thumbnailer`。 | 按仓库 Qt 6 规范提供输入法与主题插件；补齐 `breeze` 图标主题、SVG 渲染及 AppImage 缩略图器。 |
| 图标定位 | 动态定位 `pcmanfm-qt.svg` 或 `breeze` 的 `system-file-manager.svg`。 | 避免不同打包版本图标路径变动导致构建失败。 |
| 元数据 | 增加 `MAIN_BIN="pcmanfm-qt"` 与 `DEPLOY_QT=1`。 | 同次收集了 `pcmanfm-qt` 和 `appimage-thumbnailer` 两个可执行文件，需显式固定启动主入口并部署 Qt 6 运行时。 |
| 语言环境 | 不生成包内中文 locale，不强制设置 `LANG`/`LANGUAGE`。 | 按需求保持宿主默认语言环境，同时保留 Qt 6 Fcitx5/IBus 输入上下文支持。 |
| 资源收集 | 初次调用 quick-sharun 时传入 `/usr/share/pcmanfm-qt` 和 `/usr/share/libfm-qt6`。 | 在收集阶段同时部署应用数据，并由 quick-sharun 处理程序内的数据路径。 |
| 图标回退与缩略图 | 随包复制 `breeze`/`hicolor`、`/usr/share/mime`，写入默认 `FallbackIconThemeName=breeze`（通过 hook 追加 `XDG_CONFIG_DIRS`）与相对命令名的 `appimage-thumbnailer.thumbnailer`。 | 避免精简桌面环境回退到缺失的 `oxygen` 图标主题，并让 `libfm-qt` 直接通过包内 `PATH` 与 `XDG_DATA_DIRS` 调用 `appimage-thumbnailer`。 |
