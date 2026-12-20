# Linux WiFi Hotspot 固定配置依据

| 位置 | 配置 | 依据 |
| --- | --- | --- |
| [构建工作流](../../.github/workflows/build.yml) | `ubuntu-24.04`，x86_64 | 使用 [Ubuntu 24.04 的 glibc 2.39](https://packages.ubuntu.com/noble/libc6) 及配套运行库。原先为满足 libpng 版本要求选用 Ubuntu 26.04，实机启动时部分随包库要求 `GLIBC_2.43`，已改用较低的构建基线。 |
| libpng 来源 | `resolute-updates/main`，amd64 | [官方 v5.0.0 DEB](https://github.com/lakinduakash/linux-wifi-hotspot/releases/tag/v5.0.0) 要求 `libpng16-16t64 >= 1.6.46`，[Ubuntu 24.04](https://packages.ubuntu.com/en/noble/libs/libpng16-16t64) 提供 1.6.43。仅从 Ubuntu 26.04 更新仓库选取[运行库](https://packages.ubuntu.com/en/resolute-updates/libs/libpng16-16t64)和[同版本开发包](https://packages.ubuntu.com/en/resolute/libpng-dev)。运行库在 amd64 上要求 `libc6 >= 2.29`。公共入口使用 [Ubuntu 官方密钥](https://documentation.ubuntu.com/security/software-integrity/image-verification/)验证索引签名和软件包摘要，不向运行器添加其他发行版的软件源。 |
| [构建脚本](../build_linux-wifi-hotspot.sh) | `linux-wifi-hotspot_{version}_amd64.deb` | 依据正式发布的资产名动态选择版本。构建时校验官方摘要，不固定应用版本。 |
| [GTK 入口](../patches/wihotspot.sh) | `Adwaita:dark`、GTK 3 输入模块 | 使用 [GTK 官方深色变体](https://docs.gtk.org/gtk3/running.html) 和发行版的 Adwaita 图标。保留会话选定的输入法，缺省时参考 XIM 标识。 |
| [授权入口](../patches/authorize.sh) | `/usr/bin/pkexec`、`/etc/create_ap.conf` | 使用[系统授权程序](https://polkit.pages.freedesktop.org/polkit/pkexec.1.html)的绝对路径避免递归。配置文件名来自[上游定义](https://github.com/lakinduakash/linux-wifi-hotspot/blob/v5.0.0/src/ui/read_config.h)，仅作为请求标识。 |
| [用户配置](../patches/wihotspot.sh) | `~/.config/linux-wifi-hotspot/` 下的 `create_ap.conf` 和 `hostapd.accept` | 按应用约定保存个人参数。首份配置来自官方 DEB 的 `etc/create_ap.conf`，白名单字段使用文件名，避免把用户主目录拼进上游命令。 |
| [界面路径](../patches/gui-paths.c) | `/etc/create_ap.conf`、`/etc/hostapd/hostapd.accept`、`/tmp/wihotspot_qr.png` | 对照[配置读取](https://github.com/lakinduakash/linux-wifi-hotspot/blob/v5.0.0/src/ui/read_config.cpp)、[白名单和二维码](https://github.com/lakinduakash/linux-wifi-hotspot/blob/v5.0.0/src/ui/h_prop.c)及[图片显示](https://github.com/lakinduakash/linux-wifi-hotspot/blob/v5.0.0/src/ui/qr_ui.c)中的文件访问，只在普通用户界面中转换路径。 |
| [接口临时配置](../patches/networkmanager.sh) | `/run/NetworkManager/conf.d/90-wihotspot-<热点接口名>.conf` | 使用 [NetworkManager 运行时配置目录和设备匹配规则](https://networkmanager.dev/docs/api/latest/NetworkManager.conf.html)，用实际接口名区分实例，通过 [nmcli 的 conf 重载](https://networkmanager.dev/docs/api/latest/nmcli.html)应用和撤销配置。 |

以上路径来自上游文件接口、系统规范和应用的存储约定。旧包的启动报错和构建环境调整见 [README 核对记录](../README.md#核对记录)，修复后的运行结果见[实机验证](../README.md#实机验证)。
