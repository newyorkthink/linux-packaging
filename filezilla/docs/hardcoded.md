# FileZilla 固定配置

| 项目 | 值 | 依据 |
| --- | --- | --- |
| 构建基线 | Ubuntu 24.04（`ubuntu-24.04`） | 与本仓库同类 `linuxdeploy` GTK3 应用保持一致的 glibc 2.39 基线。 |
| 应用与资源包 | `filezilla`、`filezilla-common` | Ubuntu 24.04 官方 `universe` 仓库提供主程序、`fzsftp`、`fzputtygen`、私有库、图标及 `zh_CN` 翻译，版本动态取自当前仓库安装版本。 |
| GTK 主版本 | `DEPLOY_GTK_VERSION=3` | Ubuntu 24.04 `filezilla` 链接 `libwxgtk3.2-1t64`（wxGTK3 / GTK3）。 |
| 界面主题 | `GTK_THEME=Adwaita:dark` | `linuxdeploy` GTK 插件无暗色门户配置时会写入 `Adwaita:light`，在 `AppRun` 覆盖为包内深色主题。 |
| GIO 模块目录 | `usr/lib/x86_64-linux-gnu/gio/modules` | Ubuntu 24.04 x86_64 multiarch 标准 GIO 模块路径。 |
| 包内中文环境 | `zh_CN.utf8`（软链 `zh_CN.UTF-8`）、`LC_ALL=zh_CN.UTF-8`、`LANG=zh_CN.UTF-8`、`LANGUAGE=zh_CN:zh` | `filezilla-common` 自带 `/usr/share/locale/zh_CN/LC_MESSAGES/filezilla.mo`，运行时不依赖宿主生成中文 locale；同时通过 `exec env` 传入 `LC_ALL` 覆盖宿主继承的高优先级 locale。 |
| 辅助程序依赖收集 | `$APPDIR/usr/bin/fzsftp`、`$APPDIR/usr/bin/fzputtygen` | `filezilla` DEB 包清单包含这两个同目录辅助可执行文件，用于 SFTP 与 PuTTY 密钥处理。 |
