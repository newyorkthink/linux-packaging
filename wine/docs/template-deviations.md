# Wine Staging 模板差异说明

## 模板与构建来源

构建使用 Arch 官方仓库的 `wine-staging`，按 [arch-native.sh](../../Templates/quick-sharun/arch-native.sh) 从系统入口收集。Arch 已切换到新 WoW64，64 位 Unix 运行时可运行 32 位及 64 位 Windows 程序。成品内仍需保留两种 Windows 架构的 DLL。见[打包分类](../../Docs/packaging-classification.md#从系统真实入口收集)和 [Arch 迁移公告](https://archlinux.org/news/transition-to-the-new-wow64-wine-and-wine-staging/)。

| 处理 | 当前实现与依据 |
| --- | --- |
| 图标与桌面文件 | 由公共 GitHub 入口读取固定提交中的 Papirus 图标。桌面文件使用 Arch 包提供的 `/usr/share/applications/wine.desktop`。 |
| 依赖收集 | 在构建目录的临时 Prefix 中运行 quick-sharun，显式收集 Wine 入口、Unix 库、字体、多媒体和 Winetricks 常用工具。启用 SDL、PipeWire、GStreamer、Vulkan 和 OpenGL 部署。 |
| Wine 数据与 Winetricks | 保留 Arch 包的完整 `/usr/share/wine/`，包括 Mono、Gecko、字体、NLS 和 `wine.inf`。Wine 按自身位置查找 `AppDir/share/wine/`。Winetricks 由公共入口从默认分支源码中取得。见 [Wine 数据路径](https://github.com/wine-mirror/wine/blob/wine-11.23/dlls/ntdll/unix/loader.c#L383-L408)。 |
| Wine Unix 加载器 | 沿用恢复原始 Wine 加载器并把 `anylinux.so` 加入包内 libc 的做法。启动 hook 将链接器写入当前账号拥有的私有临时目录，遇到其他账号占用同一路径时退出。实现差异见[上游差异](./pkgforge-differences.md)。 |
| 启动与语言 | 无参数直接打开 AppImage 时进入 `winecfg`。命令和参数由 AnyLinux 的启动入口分派。简体中文 locale 在构建时生成，运行时沿用 Wine 的默认或用户指定 Prefix。 |
| Fontconfig 隔离 | 构建时写入 `AppDir/etc/fonts/wine-fonts.conf` 并在 `.env` 中设置 `FONTCONFIG_FILE` 与 `FONTCONFIG_PATH`，仅扫描系统 `/usr/share/fonts` 并将缓存隔离到 XDG 缓存目录 `wine-appimage-fontconfig`，避免与宿主机 fontconfig 缓存版本冲突导致每次启动重扫字体。 |
| Windows DLL | 分别使用 MinGW 的 x86_64 和 i686 工具剥离对应 Windows DLL 的调试符号。 |
