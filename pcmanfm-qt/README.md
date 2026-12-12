# PCManFM-Qt

使用 Arch 官方仓库 `extra/pcmanfm-qt`（Qt 6）与 `quick-sharun` 构建标准 AppImage。

## 打包要点

- **来源与版本**：安装 Arch 官方 `pcmanfm-qt` 及 Qt 6 主题/输入插件（`fcitx5-qt`、`qt6ct`、`kvantum`、`lxqt-qtplugin`、`qt6-svg`），版本号由公共入口读取 `pacman` 实际安装版本。
- **语言与输入法**：保持宿主默认语言环境，不在 `AppDir/.env` 中强制写入 `LANG`/`LANGUAGE`；打包后核验 Qt 6 的 `libcomposeplatforminputcontextplugin.so`、`libfcitx5platforminputcontextplugin.so`、`libibusplatforminputcontextplugin.so` 均已收入 `AppDir`。
- **图标主题**：随包内置 `breeze` 与 `hicolor` 图标主题以及 `/usr/share/mime`；通过 `AppDir/etc/xdg/pcmanfm-qt/default/settings.conf` 与启动 hook 将包内配置目录追加到 `XDG_CONFIG_DIRS` 末尾，在精简桌面（如 i3wm）无现有配置时默认回退到 `breeze` 图标主题，不覆盖用户 `~/.config/pcmanfm-qt` 配置。
- **AppImage 缩略图**：随包内置 AUR `appimage-thumbnailer`（纯 Rust v5+，支持 SquashFS 与 DwarFS 格式 AppImage）及相对命令名的 `AppDir/share/thumbnailers/appimage-thumbnailer.thumbnailer`，无需在宿主机额外安装 `.deb`。

## 使用说明

- 如目录中的大型 `.AppImage` 未显示图标缩略图，可在 PCManFM-Qt 的 **Edit → Preferences → Thumbnail** 中调大缩略图大小上限或关闭外部缩略图大小限制。

## 验证状态

- 已静态核对打包脚本、资源路径及工作流登记。首次构建、Linux 实机运行、Fcitx5 输入与 AppImage 缩略图预览待验证。
