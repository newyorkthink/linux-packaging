# PCManFM-Qt

使用 Arch 官方仓库 `extra/pcmanfm-qt`（Qt 6）与 `quick-sharun` 构建标准 AppImage。

## 打包要点

- **来源与版本**：安装 Arch 官方 `pcmanfm-qt`、Qt 6 主题与输入插件（`fcitx5-qt`、`qt6ct`、`kvantum`、`lxqt-qtplugin`、`qt6-svg`）、`qt6-translations`、`gvfs`、`breeze-icons`、`lxqt-menu-data` 和 AUR `appimage-thumbnailer`。版本号由公共入口读取 `pacman` 实际安装版本。
- **中文界面与字体兜底**：构建时在包内生成 `zh_CN.utf8` locale，并通过 `AppDir/.env` 设置 `LANG`、`LANGUAGE`、`LC_MESSAGES` 和 `LOCPATH`，运行环境无需安装中文语言包或生成系统中文 locale。由于 `pcmanfm-qt` 和 `libfm-qt6` 内嵌了 UTF-16 硬编码翻译路径，构建通过 `PATH_MAPPING` 将 `/usr/share/pcmanfm-qt/translations` 和 `/usr/share/libfm-qt6/translations` 映射到包内，同时补入 `qt_zh_CN.qm`、`qtbase_zh_CN.qm`，并在 `AppDir/bin/qt.conf` 和 `AppDir/shared/bin/qt.conf` 写入 `Translations` 路径。字体方面通过 `AppDir/etc/fonts/pcmanfm-qt-fonts.conf` 先加载宿主机 `/etc/fonts/fonts.conf`，再追加包内 `share/fonts`（含文泉驿微米黑），宿主机继续使用原有字体，缺少中文字体的精简系统也能正常显示中文。
- **中文输入**：打包后核验 Qt 6 的 `libcomposeplatforminputcontextplugin.so`、`libfcitx5platforminputcontextplugin.so`、`libibusplatforminputcontextplugin.so` 均已收入 `AppDir`，不覆盖宿主输入法环境变量。
- **图标与包内统一官方深色外观**：随包原样提供 Arch 官方 `breeze`、`breeze-dark`、`hicolor` 图标主题、MIME 数据库以及 `qt6ct` 软件包自带的官方 `darker.conf` 配色（不手写任何自定义颜色或样式表）。启动 hook 将 `$APPDIR/share` 放在 `XDG_DATA_DIRS` 首位，把 `$APPDIR/etc/xdg` 追加到 `XDG_CONFIG_DIRS` 末尾，并统一清除外部 `QT_STYLE_OVERRIDE`、启用包内 `qt6ct` 插件，在进程内将 `~/.config/qt6ct` 映射到包内默认配置（`Fusion` + 官方 `darker.conf` + 官方 `breeze-dark` 图标），确保在宿主机、虚拟机或任何其他环境打开的外观完全一致，且不改动用户 `~/.config/`。
- **GVFS 客户端**：收集 `/usr/lib/gio/modules/libgvfsdbus.so` 及其运行库 `libgvfscommon.so`，启动 hook 将 `GIO_MODULE_DIR` 指向包内 `$APPDIR/lib/gio/modules`，供包内 GIO 通过会话总线连接系统 GVFS 守护进程。
- **AppImage 缩略图**：随包内置 AUR `appimage-thumbnailer`（纯 Rust v5+，支持 SquashFS 与 DwarFS 格式 AppImage）及相对命令名的 `AppDir/share/thumbnailers/appimage-thumbnailer.thumbnailer`，无需在宿主机额外安装 `.deb`。
- **外部终端与子进程宿主环境还原**：启动 hook 在修改包内环境变量前先保存宿主原本的 `LANG`、`LANGUAGE`、`LC_MESSAGES`、`FONTCONFIG_FILE`、`QT_QPA_PLATFORMTHEME`、`QT_STYLE_OVERRIDE`、`XDG_DATA_DIRS` 和 `XDG_CONFIG_DIRS`；随包编译进 `AppDir/lib/sharun-preload/pcmanfm-qt-host-env.so` 的 [restore_host_env.c](./patches/restore_host_env.c) 仅在启动外部宿主程序（如“在终端中打开”、双击打开文件、`xdg-open`、`gio-launch-desktop`）时将这些变量还原为宿主原值并移除临时 `PCMANFM_HOST_*` 变量，不影响 `pcmanfm-qt` 自身和包内 `appimage-thumbnailer`。

## 使用说明

- **回收站、计算机与网络共享的系统依赖**：PCManFM-Qt 依赖系统 GVFS 守护进程提供回收站（`trash:///`）、侧栏 **计算机**（`computer:///`）和 **网络**（`network:///`）。AppImage 已内置 GVFS 客户端模块；如果宿主机或虚拟机未安装 `gvfs`，侧栏仍不显示回收站，删除文件会直接永久删除，无法从回收站还原。
  - 在 Kali Linux / Debian 系系统上，仅需要回收站和侧栏 **计算机** 时，安装 `gvfs`（会自动带入 `gvfs-daemons`）：
    ```bash
    # 安装 GVFS 及回收站后台守护进程
    sudo apt install gvfs
    ```
  - 还需要通过侧栏 **网络** 访问 SMB、SFTP 等局域网共享时，再额外安装 `gvfs-backends`：
    ```bash
    # 安装 GVFS 网络后端
    sudo apt install gvfs-backends
    ```
- 如目录中的大型 `.AppImage` 未显示图标缩略图，可在 PCManFM-Qt 的 **编辑 → 首选项 → 缩略图**（英文界面为 **Edit → Preferences → Thumbnail**）中调大缩略图大小上限或关闭外部缩略图大小限制。
- 包内默认回退图标主题为官方 `breeze-dark`，用户已有配置优先读取。若旧配置仍保存为 `oxygen` 或浅色 `breeze`，可在 **编辑 → 首选项 → 显示** 的图标主题项中直接切换为 Breeze Dark。

## 已知限制

- 侧栏的回收站（`trash:///`）、**计算机**（`computer:///`）和 **网络**（`network:///`）依赖系统运行对应的 GVFS 守护进程。未安装系统 `gvfs` / `gvfs-backends` 时，回收站会被隐藏，点击 **计算机** 和 **网络** 会提示“不支持该操作”；已挂载的本地设备仍可从侧栏 **设备** 打开，不需要的入口可在右键菜单中选择隐藏。
- 部分确认或提示弹窗里的 Qt 6 标准按钮仍显示英文（`OK`、`Yes`、`No`），正文提示与主界面均为简体中文，不影响正常使用。

## 验证状态

- 首版 `b656ea7` 的 PCManFM-Qt 2.5.0 已通过 [GitHub Actions 构建并发布](https://github.com/newyorkthink/linux-packaging/actions/runs/48950152511)。运行反馈显示文件管理器可启动并显示 AppImage 缩略图。
- 图标与深色外观修订版 `7b5c680` 已通过 [GitHub Actions 构建并发布](https://github.com/newyorkthink/linux-packaging/actions/runs/48951981979)。
- `86811b6` 已通过 [GitHub Actions 构建并发布](https://github.com/newyorkthink/linux-packaging/actions/runs/48955685368)。
- 最终版 `f341f96` 已通过 [GitHub Actions 构建并发布](https://github.com/newyorkthink/linux-packaging/actions/runs/48957635774)。

## 实机验证

### 2026-12-13：宿主机与虚拟机实机验证通过（`7c01510`）

用户已在未安装 `gvfs` 的 Kali 宿主机和已安装 `gvfs` + `gvfs-backends` 的 Kali 虚拟机中完成完整实测。

| 实测项目 | 通过结果 |
| --- | --- |
| 统一官方深色外观 | 宿主机与虚拟机打开外观完全一致（`Fusion` + 官方 `darker.conf` + 白色 `breeze-dark` 图标），未改动用户 `~/.config/`。 |
| 内置简体中文与字体兜底 | 无需在系统安装中文语言包或生成 `zh_CN.UTF-8` locale，菜单、侧栏、右键菜单、状态栏与筛选栏均正常显示简体中文。 |
| 外部终端环境还原 | 宿主机与虚拟机中右键“在终端中打开”均正常继承宿主原本的 `MonoLisa 12pt` 字体与 `en_US.UTF-8` / `en_US.utf8` 编码，无乱码、无字距拉宽。 |
| 回收站、计算机与网络 | 虚拟机安装 `gvfs` 与 `gvfs-backends` 后，`trash:///` 移入、列出与清空同步 `~/.local/share/Trash/files` 正常，`computer:///` 与 `network:///` 均可正常打开（未装 `gvfs` 的宿主机按预期提示“不支持该操作”，本地挂载盘仍可从侧栏 **设备** 正常访问）。 |
| AppImage 缩略图与菜单 | 宿主机目录中 12 个 `.AppImage` 缩略图全部正常显示；虚拟机侧栏 **应用程序**（`menu://applications/`）与共享盘 `sf_Downloads` 均可正常浏览。 |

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

### 2026-12-13 内置简体中文、字体兜底、包内统一官方 qt6ct 深色主题与 GVFS 客户端

排查实机反馈与解包后的 `AppDir` 发现：`pcmanfm-qt` 与 `libfm-qt6` 内嵌了 UTF-16 硬编码翻译路径且 `qt.conf` 缺少 `Translations` 项；包内 `share/fonts` 已含文泉驿字体但 `etc/fonts/fonts.conf` 未将其列入搜索路径；包内缺少 `libgvfsdbus.so` 导致无法连接系统 `gvfsd-trash`。期间先后试验的自写 `lxqt.conf` 出现文件区纯黑，而官方 `KvArcDark` 仅作虚拟机回退导致宿主机与虚拟机颜色不统一且图标偏暗。现已改为原样随包带入 Arch 官方 `qt6ct` 软件包自带的 `darker.conf`：启动时统一清除 `QT_STYLE_OVERRIDE`、启用包内 `QT_QPA_PLATFORMTHEME=qt6ct`，并在进程内统一通过 `PATH_MAPPING` 读取包内 `Fusion` + 官方 `darker.conf` + 官方 `breeze-dark` 图标配置，确保宿主机、虚拟机及任意机器打开的外观完全一致且不改写用户 `~/.config/`，同时补齐 `AppDir/shared/bin/qt.conf` 供 Qt 6 标准按钮翻译加载。

### 2026-12-13 外部终端乱码与字体异常修复（宿主环境还原）

在未安装系统 `zh_CN.UTF-8` locale 的 Kali 虚拟机实测中，右键“在终端中打开”启动的宿主终端出现 `â â â (kaliã¿kali)-[~]` 乱码且字符间距明显拉宽。对照解包后的 `anylinux.so` 确认：`anylinux.so` 仅在启动外部程序时清理值内包含 `$APPDIR` 的特定变量（会清掉 `LOCPATH`，但不清理 `LANG` 和 `FONTCONFIG_FILE`），导致宿主终端拿着缺少 `LOCPATH` 的 `LANG=zh_CN.UTF-8` 回退为 Latin-1 编码，并受泄漏的 `FONTCONFIG_FILE` 与 `LANG` 影响将等宽字体匹配到包内文泉驿中文字体。现新增 [patches/restore_host_env.c](./patches/restore_host_env.c) 并编译至 `AppDir/lib/sharun-preload/pcmanfm-qt-host-env.so`：启动 hook 先将宿主原本的 8 项语言、字体、主题与 XDG 环境变量存入 `PCMANFM_HOST_*`，打开外部宿主程序时自动按原值还原（原未设置则移除）并清掉临时变量，包内 `pcmanfm-qt` 与 `appimage-thumbnailer` 保持不变。
