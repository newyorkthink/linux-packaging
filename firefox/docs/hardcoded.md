# Firefox 固定配置

本页记录正式版的选择条件、软件包布局和发布约定。版本号与校验值均在构建时获取。

| 配置 | 当前取值 | 依据与用途 |
| --- | --- | --- |
| 版本与归档 | `LATEST_FIREFOX_VERSION`、`linux-x86_64/en-US/firefox-{version}.tar.xz` | 从 [Mozilla 版本清单](https://product-details.mozilla.org/1.0/firefox_versions.json) 读取正式版，在 [Mozilla 发布目录](https://archive.mozilla.org/pub/firefox/releases/) 的同版 `SHA256SUMS` 中精确匹配该路径。 |
| 程序目录 | `firefox/`、`MAIN_BIN=firefox` | [AUR 配方](https://github.com/archlinux/aur/blob/92c4ef79e4f8e8d78b4051dfd400b16cac4f9b05/PKGBUILD) 与[来源清单](https://github.com/archlinux/aur/blob/92c4ef79e4f8e8d78b4051dfd400b16cac4f9b05/.SRCINFO) 可核对官方归档和目录布局。实际打包直接使用 Mozilla 原包。 |
| 桌面资源 | `/usr/share/applications/firefox.desktop`、`/usr/share/icons/hicolor/128x128/apps/firefox.png`、`STARTUPWMCLASS=firefox` | [Arch Firefox 文件清单](https://archlinux.org/packages/extra/x86_64/firefox/files/) 提供桌面入口和图标，窗口匹配沿用应用名。 |
| GTK 3 输入 | `/usr/lib/gtk-3.0/3.0.0/immodules/` 下的 `im-ibus.so` 和 `im-fcitx5.so` | 分别来自 [IBus](https://archlinux.org/packages/extra/x86_64/ibus/files/) 和 [Fcitx5 GTK](https://archlinux.org/packages/extra/x86_64/fcitx5-gtk/files/)，与界面语言分开处理。 |
| 图形与音视频 | `DEPLOY_GTK=1`、`DEPLOY_OPENGL=1`、`DEPLOY_VULKAN=1`、`/usr/lib/libavcodec.so*`、`/usr/lib/libcanberra.so*` | 按 [GTK 规范](../../anylinux_projects.md) 和[上游封装脚本](https://github.com/pkgforge-dev/Firefox-AppImage/blob/3352850f58ae63418595f3a9e148f51a02af1aeb/make-appimage.sh#L34-L42) 收集依赖。媒体库由 [FFmpeg](https://archlinux.org/packages/extra/x86_64/ffmpeg/files/) 和 [libcanberra](https://archlinux.org/packages/extra/x86_64/libcanberra/files/) 提供。 |
| 配置文件选择 | `MOZ_LEGACY_PROFILES=1` | 按[上游封装脚本](https://github.com/pkgforge-dev/Firefox-AppImage/blob/3352850f58ae63418595f3a9e148f51a02af1aeb/make-appimage.sh#L44)在收集依赖后写入 `AppDir/.env`，避免挂载路径变化影响默认配置文件的选择。配置目录由 Firefox 决定。 |
| 发布 | `dist/firefox.AppImage`、`dist/version.txt`、`firefox` | 与[应用清单](../../.github/appimage-apps.json) 中的资产名和版本键一致。 |

首次接入时没有基于故障日志添加的兼容参数。流程见[模板差异](./template-deviations.md)，实测结果见[实机验证](../README.md#实机验证)。
