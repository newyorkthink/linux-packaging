# Smooth Scroll LinuxDeploy 专属差异

[构建脚本](../build_smooth-scroll.sh)以 [linuxdeploy-cli-apt.sh](../../Templates/appimage/linuxdeploy-cli-apt.sh) 为底稿。CLI 生成器的归档 DEB 模式要求指定标签并安装软件包，无法直接处理本项目随版本变化的文件名和只解包要求。按本次授权直接使用标准模板，保留原有工具准备、AppDir 初始化、依赖部署和最终封装步骤。

| 位置 | 处理 | 依据 |
| --- | --- | --- |
| 准备构建环境 | 安装 `libevdev2`、`libfmt9`、`libudev1` 和 `librsvg2-bin`。 | 前三项对应 Ubuntu 24.04 DEB 的动态依赖，最后一项供公共图标准备入口转换 SVG。 |
| 下载并准备应用 | 通过公共入口匹配 `smooth-scroll-{version}-ubuntu24.04_amd64.deb`，校验后仅解包，保留 `usr/bin/smooth-scroll`、服务文件和默认 TOML 的原始路径，并确认主程序与默认配置文件存在。 | [上游正式版](https://github.com/Wayne6530/smooth-scroll-linux/releases/tag/v1.11.0) 的 DEB 安装脚本会调用 systemctl 启用并启动服务，封装无需运行该脚本；显式校验关键文件可在上游调整路径时于构建期提前失败。 |
| 桌面资源 | 从与 DEB 对应的版本标签取得[官方 SVG](https://github.com/Wayne6530/smooth-scroll-linux/blob/714575f4ad5ee33b052689fc4d89f964f609c37e/web/favicon.svg)和 [MIT 许可证](https://github.com/Wayne6530/smooth-scroll-linux/blob/714575f4ad5ee33b052689fc4d89f964f609c37e/LICENSE.txt)，生成 `Terminal=true` 的 `smooth-scroll.desktop`。 | 原 DEB 没有图标或桌面入口，核心程序在前台运行。 |
| AppRun | 在导出包内 `PATH`/`LD_LIBRARY_PATH`/`XDG_DATA_DIRS` 之前处理配置。无参数或仅传入合法 `--log-level <level>` 时，前置 `-c` 加载调用用户的 `~/.config/smooth-scroll/smooth-scroll.toml`。仅在路径既不存在也不是符号链接时，从[包内默认值](https://github.com/Wayne6530/smooth-scroll-linux/blob/714575f4ad5ee33b052689fc4d89f964f609c37e/config/smooth-scroll.toml)先写入同目录临时文件，再优先通过硬链接无覆盖落盘（不支持硬链接时回退防覆盖写入）。其他参数原样转发。 | `AppDir/usr/lib` 包含 Ubuntu 24.04 的 `libcap.so.2` 与 `libudev.so.1`，前置配置初始化可避免宿主命令受包内库路径影响。[上游入口](https://github.com/Wayne6530/smooth-scroll-linux/blob/714575f4ad5ee33b052689fc4d89f964f609c37e/src/smooth_scroll.cpp) 默认从当前目录读取配置且支持单独使用 `--log-level`；跳过已有符号链接与临时文件落盘可避免悬空软链接、并发启动或中断写入导致异常。 |
| sudo 启动 | 当有效用户为 `root`、`SUDO_USER` 非空且不为 `root` 时，补充 `/usr/sbin:/sbin` 定位宿主机 `runuser`。AppRun 先打开包内模板，再通过 `runuser` 以调用者身份确定配置路径并按需创建文件。子进程返回路径后，主程序仍以 `root` 身份运行。 | [sudo](https://manpages.debian.org/trixie/sudo/sudo.8.en.html) 记录发起调用的用户名，[runuser](https://manpages.debian.org/trixie/util-linux/runuser.1.en.html) 默认设置目标用户的 `HOME`；Debian 与 Kali 等系统将 `runuser` 安装在 `/usr/sbin`，当 `sudo` 未启用 `secure_path` 时需补齐 `sbin` 路径。这样首次通过 `sudo` 启动时，新建配置也归普通用户所有。 |

未查到 pkgforge-dev 对应的打包仓库。直接采用软件开发者的正式 DEB，未引入第三方打包成品或专属代码。
