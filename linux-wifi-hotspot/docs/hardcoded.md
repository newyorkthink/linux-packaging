# Linux WiFi Hotspot 固定配置依据

| 位置 | 配置 | 依据 |
| --- | --- | --- |
| [构建工作流](../../.github/workflows/build.yml) | `ubuntu-26.04`，x86_64 | [官方 v5.0.0 DEB](https://github.com/lakinduakash/linux-wifi-hotspot/releases/tag/v5.0.0) 要求 `libpng16-16t64 >= 1.6.46`。[Ubuntu 发行版包表](https://packages.ubuntu.com/search?keywords=libpng16) 中 24.04 的 1.6.43 不能满足该要求。 |
| [构建脚本](../build_linux-wifi-hotspot.sh) | `linux-wifi-hotspot_{version}_amd64.deb` | 依据正式发布的资产名动态选择版本。构建时校验官方摘要，不固定应用版本。 |
| [GTK 入口](../patches/wihotspot.sh) | `Adwaita:dark`、GTK 3 输入模块 | 使用 [GTK 官方深色变体](https://docs.gtk.org/gtk3/running.html) 和发行版的 Adwaita 图标。保留会话选定的输入法，缺省时参考 XIM 标识。 |
| [授权入口](../patches/authorize.sh) | `/usr/bin/pkexec`、`/etc/create_ap.conf` | 使用[系统授权程序](https://polkit.pages.freedesktop.org/polkit/pkexec.1.html)的绝对路径避免递归。配置文件名来自[上游定义](https://github.com/lakinduakash/linux-wifi-hotspot/blob/v5.0.0/src/ui/read_config.h)，仅作为请求标识。 |
