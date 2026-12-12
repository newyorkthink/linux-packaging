# PCManFM-Qt

使用 Arch 官方仓库 `extra/pcmanfm-qt`（Qt 6）与 `quick-sharun` 构建标准 AppImage。

## 打包要点

- **来源与版本**：安装 Arch 官方 `pcmanfm-qt` 及 Qt 6 主题/输入插件（`fcitx5-qt`、`qt6ct`、`kvantum`、`lxqt-qtplugin`、`qt6-svg`），版本号由公共入口读取 `pacman` 实际安装版本。
- **语言与输入法**：保持宿主默认语言环境，不在 `AppDir/.env` 中强制写入 `LANG`/`LANGUAGE`；打包后核验 Qt 6 的 `libcomposeplatforminputcontextplugin.so`、`libfcitx5platforminputcontextplugin.so`、`libibusplatforminputcontextplugin.so` 均已收入 `AppDir`。
- 随包提供 `breeze`、`breeze-dark` 和 `hicolor` 图标主题以及 MIME 数据库。启动 hook 优先搜索 `$APPDIR/share`，并将 `$APPDIR/etc/xdg` 追加到系统配置搜索路径末尾。在外部未指定 `QT_QPA_PLATFORMTHEME` 时，使用包内 Qt6ct 插件读取用户的图标主题和调色板设置。
- **AppImage 缩略图**：随包内置 AUR `appimage-thumbnailer`（纯 Rust v5+，支持 SquashFS 与 DwarFS 格式 AppImage）及相对命令名的 `AppDir/share/thumbnailers/appimage-thumbnailer.thumbnailer`，无需在宿主机额外安装 `.deb`。

## 使用说明

- 如目录中的大型 `.AppImage` 未显示图标缩略图，可在 PCManFM-Qt 的 **Edit → Preferences → Thumbnail** 中调大缩略图大小上限或关闭外部缩略图大小限制。
- 包内 `breeze` 是默认配置里的回退图标主题。已有配置优先读取。若旧配置仍使用 `oxygen`，且 **Edit → Preferences → Display** 显示 **Icon theme**，可直接在这里选用 Breeze。

## 验证状态

- 首版 `b656ea7` 的 PCManFM-Qt 2.5.0 已通过 [GitHub Actions 构建并发布](https://github.com/newyorkthink/linux-packaging/actions/runs/48950152511)。运行反馈显示文件管理器可启动并显示 AppImage 缩略图。
- Fcitx5 输入待实机验证。

## 修复记录

### 2026-12-12 文件夹图标与深色外观

首版运行时出现文件夹图标缺失和浅色界面。`build_pcmanfm-qt.sh` 补入 `breeze-dark`，明确包内图标和默认配置的搜索顺序，并在外部未指定平台主题时启用 Qt6ct。修订版的文件夹图标和深色外观待实机确认。
