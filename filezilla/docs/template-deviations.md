# FileZilla 模板差异

底稿为 [GTK Ubuntu 仓库模板](../../Templates/appimage/linuxdeploy-gtk-apt.sh)。构建在 Ubuntu 24.04 上通过 `Common/apt/install_packages.sh` 安装并由 `Common/apt/extract_installed_package.sh` 同版本解包 `filezilla` 与 `filezilla-common`。

## 专属差异

| 分区 | 差异 | 原因 |
| --- | --- | --- |
| 准备桌面资源和运行库 | 调用 `Common/apt/download_and_extract_packages.sh` 解包 `adwaita-icon-theme` 与 `gnome-themes-extra-data`。 | 补齐包内 GTK3 图标与主题资源，避免跨发行版缺少基础主题。 |
| 准备桌面资源和运行库 | 调用 `Common/linuxdeploy/prepare_locale.sh` 生成 `zh_CN.utf8`，并创建 `zh_CN.UTF-8` 软链接。 | `filezilla-common` 自带简体中文翻译（`filezilla.mo`）；同时保留两种目录名兼容 glibc `LOCPATH` 查找。 |
| 准备 AppRun | 在标准化环境变量之后固定 `GTK_THEME=Adwaita:dark`，设置包内 `LOCPATH`，并通过 `exec env LC_ALL=zh_CN.UTF-8 LANG=zh_CN.UTF-8 LANGUAGE=zh_CN:zh` 启动主程序。 | `linuxdeploy` 的 GTK 插件在未检测到桌面暗色外观配置时会导出 `GTK_THEME=Adwaita:light`；同时宿主环境若导出高优先级 `LC_ALL`（如 `en_US.utf8`）会覆盖 `LANG`，导致界面回退浅色与英文。实测 `linuxdeploy` 已将 `libfzclient-*.so` 迁入 `usr/lib` 并设置 `$ORIGIN/../lib`，无需额外向 `LD_LIBRARY_PATH` 添加 `x86_64-linux-gnu`。 |
| 核心打包 | 在第二次 `linuxdeploy` 调用中追加 `--deploy-deps-only "$APPDIR/usr/bin/fzsftp" --deploy-deps-only "$APPDIR/usr/bin/fzputtygen"`。 | `filezilla.desktop` 仅指向主程序 `filezilla`，显式收集两个同包辅助程序的共享库依赖，保障 SFTP 连接和密钥转换可用。 |

工作区准备、工具下载、空 AppDir 初始化、GTK3 插件部署与最终封装均保持标准模板调用，不新增第 14 份模板。
