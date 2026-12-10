# Wine Staging 与 pkgforge-dev/wine-AppImage 的差异

对照官方的[构建脚本](https://github.com/pkgforge-dev/wine-AppImage/blob/a28813d67ea1ee9c8902dd0f003469f6b70b50b1/make-appimage.sh)、[依赖脚本](https://github.com/pkgforge-dev/wine-AppImage/blob/07db43971828cd271e242cec654fb96fa52feef5/get-dependencies.sh)和[构建工作流](https://github.com/pkgforge-dev/wine-AppImage/blob/92e6fb80924a6dae3fe6e61bbfa3d958fc7f1693/.github/workflows/appimage.yml)。

## 沿用的处理

| 处理 | 本仓库实现 |
| --- | --- |
| 图形、音频和多媒体 | 沿用 `DEPLOY_SDL`、`DEPLOY_PIPEWIRE`、`DEPLOY_GSTREAMER`、`DEPLOY_VULKAN` 和 `DEPLOY_OPENGL`。继续显式收集 Wine、辅助命令、字体库、FFmpeg 和 7zip，按仓库单行规范调用 quick-sharun。 |
| Wine 11.8 以来的加载器兼容 | 上游记录直接向 Wine ELF 加入 `anylinux.so` 会因 ELF 加载命令空间不足而失败。沿用 Unix 库相对链接、恢复原始加载器和 `patchelf --add-needed anylinux.so ./AppDir/shared/lib/libc.so.6` 的处理。见[上游封装脚本的链接器阶段](https://github.com/pkgforge-dev/wine-AppImage/blob/a28813d67ea1ee9c8902dd0f003469f6b70b50b1/make-appimage.sh#L49-L71)。 |
| DLL 剥离 | 沿用上游的 x86_64 和 i686 MinGW strip 命令，分别处理两种架构的 Windows DLL。 |

## 本仓库的调整

| 上游做法 | 本仓库的处理与原因 |
| --- | --- |
| 安装 Arch `wine`、裁剪版 FFmpeg 和 AUR 的 `zenity-rs-bin` | 使用 Arch 官方 `wine-staging`、`ffmpeg` 和 `zenity`，继续跟踪 Staging。 |
| 用 `tr /dev/urandom` 管道取随机解释器名，启动时复制到 `/tmp` | 构建时只读取固定长度的随机字节，避免严格模式下管道提前关闭。启动时校验临时目录的所有者和权限，在目录内原子写入链接器。 |
| 直接下载图标及 Winetricks | 图标继续使用原 Papirus 提交，改由公共认证入口读取。Winetricks 通过公共源码归档入口下载。 |
| 用 `ADD_HOOKS`、`UPINFO` 启用自更新 | 更新沿用本仓库的 `latest` Release 和统一版本清单，上游自更新 hook 与更新信息不启用。 |
| 使用标准主程序入口 | 保留旧包无参数打开 `winecfg` 的行为，其他命令和参数使用 [AnyLinux 的标准分派](https://github.com/pkgforge-dev/Anylinux-AppImages/blob/2e3e488fcd176fcfc9bb580e0ce26544c51af9e1/useful-tools/quick-sharun.sh#L4282-L4340)。 |
| Wine 数据及语言 | 补齐 Arch 的 Wine 数据、Mono、Gecko 和构建时生成的简体中文 locale。 |
| 直接沿用宿主机 Fontconfig 配置与缓存 | 内置独立 `AppDir/etc/fonts/wine-fonts.conf` 并通过 `.env` 指向 XDG 独立缓存目录 `wine-appimage-fontconfig`，避免跨发行版缓存版本冲突和扫描大量用户字体引起的 20 秒以上启动卡顿。 |
