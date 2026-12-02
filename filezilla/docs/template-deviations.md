# FileZilla 模板差异

底稿为 [GTK Ubuntu 仓库模板](../../Templates/appimage/linuxdeploy-gtk-apt.sh)。构建在 Ubuntu 24.04 上通过 `Common/apt/install_packages.sh` 安装并由 `Common/apt/extract_installed_package.sh` 同版本解包 `filezilla` 与 `filezilla-common`。

## 专属差异

| 分区 | 差异 | 原因 |
| --- | --- | --- |
| 准备桌面资源和运行库 | 调用 `Common/apt/download_and_extract_packages.sh` 解包 `adwaita-icon-theme` 与 `gnome-themes-extra-data`。 | 补齐包内 GTK3 图标与主题资源，避免跨发行版缺少基础主题。 |
| 准备桌面资源和运行库 | 调用 `Common/linuxdeploy/prepare_locale.sh` 生成 `zh_CN.utf8`，并创建 `zh_CN.UTF-8` 软链接。 | `filezilla-common` 自带简体中文翻译（`filezilla.mo`）；同时保留两种目录名兼容 glibc `LOCPATH` 查找。 |
| 准备 AppRun | 增加简体中文环境块（`LOCPATH`、`LANG`、`LANGUAGE`），并在 `LD_LIBRARY_PATH` 前加入 `$HERE/usr/lib/x86_64-linux-gnu`。 | 加载包内中文 locale 与 `filezilla` 打包在 multiarch 目录下的私有运行库（`libfzclient-*.so`）。 |
| 核心打包 | 在第二次 `linuxdeploy` 调用中追加 `--deploy-deps-only "$APPDIR/usr/bin/fzsftp" --deploy-deps-only "$APPDIR/usr/bin/fzputtygen"`。 | `filezilla.desktop` 仅指向主程序 `filezilla`，显式收集两个同包辅助程序的共享库依赖，保障 SFTP 连接和密钥转换可用。 |

工作区准备、工具下载、空 AppDir 初始化、GTK3 插件部署与最终封装均保持标准模板调用，不新增第 14 份模板。
