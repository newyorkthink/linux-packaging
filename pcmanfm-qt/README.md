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

## 已知限制

- 侧栏的 **Computer**（`computer:///`）和 **Network**（`network:///`）依赖 GVFS 后端。本次运行反馈中，这两个入口提示 `Operation not supported`。已挂载的本地设备可从侧栏 **Devices** 打开，支持卸载或弹出的设备会提供相应操作。可在这两个入口的右键菜单中选择 **Hide**。

## 验证状态

- 首版 `b656ea7` 的 PCManFM-Qt 2.5.0 已通过 [GitHub Actions 构建并发布](https://github.com/newyorkthink/linux-packaging/actions/runs/48950152511)。运行反馈显示文件管理器可启动并显示 AppImage 缩略图。
- 图标与深色外观修订版 `7b5c680` 已通过 [GitHub Actions 构建并发布](https://github.com/newyorkthink/linux-packaging/actions/runs/48951981979)。
- `86811b6` 已通过 [GitHub Actions 构建并发布](https://github.com/newyorkthink/linux-packaging/actions/runs/48955685368)。
- 最终版 `f341f96` 已通过 [GitHub Actions 构建并发布](https://github.com/newyorkthink/linux-packaging/actions/runs/48957635774)。

## 实机验证

### 2026-12-12：用户实机验证通过

用户已确认 PCManFM-Qt AppImage 实机验证通过。

| 实测项目 | 通过结果 |
| --- | --- |
| 启动 | 宿主机与虚拟机均可正常启动，终端无异常报错。 |
| 图标与深色外观 | 普通目录与特殊目录均显示蓝色 Breeze 图标，深色外观和侧栏图标正常。 |
| Fcitx5 中文输入 | 搜索对话框可正常调用 Fcitx5 并输入中文。 |
| 缩略图 | AppImage、图片和 MP4 视频的缩略图显示正常。 |
| 应用菜单与打开方式 | 侧栏 **Applications** 分类与应用列表、右键“打开方式 → 其他应用程序”分类树均正常显示。 |
| 文件关联与挂载盘 | 双击图片可自动调用 `qView`，宿主机外接挂载盘与虚拟机共享盘均可正常访问。 |

## 修复记录

### 2026-12-12 文件夹图标与深色外观

首版运行时出现文件夹图标缺失和浅色界面。`build_pcmanfm-qt.sh` 补入 `breeze-dark`，明确包内图标和默认配置的搜索顺序，并在外部未指定平台主题时启用 Qt6ct。

### 2026-12-12 Breeze 48px 目录 MIME 图标

实机反馈显示，普通目录图标呈约 22px 的白色线框。libfm-qt 优先使用 `GFileInfo` 给出的文件图标。普通本地目录的 GIO 图标候选中，`inode-directory` 排在通用的 `folder` 前。 [libfm-qt 取图标逻辑](https://github.com/lxqt/libfm-qt/blob/2.5.0/src/core/fileinfo.cpp#L272-L278) · [GLib 候选顺序](https://github.com/GNOME/glib/blob/2.90.0/gio/gcontenttype-fdo.c#L443-L451)

上一版使用的 Breeze Icons 6.32.0 缺少 48px 的 `inode-directory.svg`，同名图标会从其他已提供的尺寸查找。本次在打包阶段补齐 48px 的相对软链接和索引。 [KDE Bug #506107 的上游修复](https://github.com/KDE/breeze-icons/commit/7e5fae7934ff14d73702c074da2926b9b4c08dbc)

### 2026-12-12 补齐 Applications 菜单定义

运行反馈显示，点击侧栏 **Applications**（`menu://applications/`）会提示缺少 `lxqt-applications-fm.menu`。上一版构建环境已通过 libfm-qt 的依赖安装 `lxqt-menu-data`。本次将该包的两个应用菜单定义和 LXQt 分类资源纳入 AppImage，供 **Applications** 和 **打开方式 → 其他应用程序** 使用。 [LXQt 菜单文件说明](https://github.com/lxqt/lxqt-menu-data/blob/2.5.0/README.md#menu-files)
