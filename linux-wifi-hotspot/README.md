# Linux WiFi Hotspot

将 [Linux WiFi Hotspot](https://github.com/lakinduakash/linux-wifi-hotspot) 的官方 amd64 DEB 封装为 `linux-wifi-hotspot.AppImage`，用于在 Linux 桌面创建、查看和停止 Wi-Fi 热点。图形界面使用 GTK 3，热点后端为上游 Bash 脚本 `create_ap`。

## 运行

在 Linux 终端进入 AppImage 所在目录，以普通用户身份运行。

```bash
# 首次使用时为下载的 AppImage 添加执行权限。
chmod +x ./linux-wifi-hotspot.AppImage

# 启动图形界面。
./linux-wifi-hotspot.AppImage
```

- 宿主需要支持 AP 模式的无线网卡和驱动、可运行 Type 2 AppImage 的环境、Bash、`ip`、`iptables`、常用系统工具、`/usr/bin/pkexec` 和桌面会话的 Polkit 授权代理。单卡并发受驱动、信道和监管域限制。
- 界面沿用上游语言，使用 GTK 3 官方 `Adwaita:dark`。中文输入需要宿主已运行 Fcitx5 或 IBus。包内没有应用自身的简体中文翻译。
- 启动时查询热点状态、创建或停止热点、查看客户端都可能请求授权。授权窗口中的程序是原始 AppImage。确认来源与路径可信后再授权。授权后由独立挂载的 AppImage 进入后端，图形界面始终以普通用户运行。
- 首次启动从包内模板初始化个人配置。点击创建热点后，界面会先保存参数，再请求系统授权。取消授权或启动失败不会撤销已保存的参数。上游界面在组装保存请求时仍会短暂通过进程参数传递口令。
- 开启热点会影响无线接口、NetworkManager、IPv4 转发、DHCP、DNS 和防火墙。停止时请使用界面的停止按钮，等热点退出后再关闭窗口或移动文件。程序不安装系统服务或免密规则，不自动配置透明代理、IPv6 隔离或断网保护。

## 运行文件和系统影响

**个人配置保存在 `~/.config/linux-wifi-hotspot/`。** 移动或替换 AppImage 不影响这个目录。程序运行时不需要手动解包，也不直接向宿主机的 `/usr/`、`/etc/` 写文件。系统服务仍按宿主策略维护自己的状态。

### 四项上游行为与重启后的状态

本版保留上游 v5.0.0 的操作流程。下表以默认的 NAT 共享模式为例，说明[图形界面](https://github.com/lakinduakash/linux-wifi-hotspot/blob/v5.0.0/src/ui/h_prop.c)、[热点脚本](https://github.com/lakinduakash/linux-wifi-hotspot/blob/v5.0.0/src/scripts/create_ap)和本版[授权适配](./patches/authorize.sh)的处理方式。

| 项目 | 创建和运行热点时 | 正常停止热点后 | 重启电脑后 |
| --- | --- | --- | --- |
| Wi-Fi 密码传递 | 在界面输入热点密码。保存时，有权查看子进程参数的用户可短暂看到明文密码。系统 `/usr/bin/pkexec` 的命令行不含该密码 | 已保存的密码留在 `~/.config/linux-wifi-hotspot/create_ap.conf`，文件权限为 `600` | 个人配置和密码仍保留 |
| 无线网卡节能 | 脚本使用 `iw` 时会尝试关闭物理无线网卡的节能模式 | 脚本不主动恢复原来的节能状态 | 网卡驱动和 NetworkManager 按启动配置设置节能状态 |
| 防火墙放行范围 | 脚本添加临时 `iptables` 规则。放行 DNS（TCP/UDP 5353）和 DHCP（UDP 67）的入站规则也可匹配其他网卡的流量 | 脚本撤销本次添加的规则，不将规则写入持久配置 | 系统按开机配置加载防火墙规则 |
| IPv4 转发 | 脚本记录全局和上网网卡的转发原值，再开启转发，不修改 `/etc/sysctl.conf` | 共用同一上网网卡的最后一个热点停止时恢复该网卡的原值，最后一个 `create_ap` 实例退出时恢复全局原值 | 系统按 `sysctl` 配置和网络服务的设置重新应用转发参数 |

### 写入目录统计

按直接存放文件或套接字的目录去重，原方案涉及 **8 类**，本次调整后涉及 **9 类**，其中只有 **1 类**用于永久保存个人配置。按接口、进程或窗口生成的随机目录分别按用途计一次。下面的编号对应后文 56 项清单。

| 目录用途 | 本版完整路径 | 创建与清理 |
| --- | --- | --- |
| 个人配置（09） | `~/.config/linux-wifi-hotspot/` | 新增，缺少时创建，退出保留 |
| NetworkManager（12） | `/run/NetworkManager/conf.d/` | 替代 `/etc/NetworkManager/`，缺少时创建，只清理本实例的文件 |
| 窗口会话（15） | `/run/user/<UID>/wihotspot.XXXXXXXX/` | 每个窗口创建，正常退出清理 |
| 临时白名单和系统锁（20、42） | `/run/` | 使用已有目录 |
| 热点锁文件（40、41） | `/tmp/` | 使用已有目录，二维码已移到窗口会话目录 |
| 热点实例（22） | `/tmp/create_ap.<网卡名>.conf.XXXXXXXX/` | 创建热点时生成，正常停止清理 |
| 热点控制套接字（28） | `/tmp/create_ap.<网卡名>.conf.XXXXXXXX/hostapd_ctrl/` | hostapd 创建，随热点目录清理 |
| 共享状态（33） | `/tmp/create_ap.common.conf/` | 按需创建，最后一个实例正常退出时清理 |
| 接口占用记录（34） | `/tmp/create_ap.common.conf/ifaces/` | 按需创建，随共享状态目录清理 |

以上 9 类中，7 类可由程序或随包工具创建，另 2 类使用已有的 `/run/` 和 `/tmp/`。按需生成的项目未必同时存在。只读挂载点、内核接口、系统服务自行维护的文件和仓库文档单独列示，不计入此数。

`$APPDIR` 指本次 AppImage 的挂载根目录。`<UID>`、`<PID>`、网卡名和接口名随运行环境变化，`XXXXXXXX` 表示随机字符。下表按常见的 `XDG_RUNTIME_DIR=/run/user/<UID>` 展开，未设置时窗口会话改用 `/tmp/wihotspot.XXXXXXXX/`，其中文件一并跟随。

### 01–08　程序、内置模板和宿主机配置

| 文件或目录 | 原路径或程序位置 | 本版处理方式 |
| --- | --- | --- |
| 01　AppImage | `<存放目录>/linux-wifi-hotspot.AppImage` | 保留文件名和官方 DEB 打包方式，支持移动位置 |
| 02　默认配置 | `$APPDIR/etc/create_ap.conf` | 保留只读模板，仅在缺少个人配置时初始化该文件，保存时从模板取默认网关 |
| 03　宿主热点配置 | `/etc/create_ap.conf` | 仅识别上游请求中的路径标识，不读写宿主文件，改用 `~/.config/linux-wifi-hotspot/create_ap.conf` |
| 04　宿主 hostapd 目录 | `/etc/hostapd/` | 不创建、不修改 |
| 05　宿主 MAC 白名单 | `/etc/hostapd/hostapd.accept` | 不读写宿主文件，改用 `~/.config/linux-wifi-hotspot/hostapd.accept` |
| 06　宿主 NetworkManager 目录 | `/etc/NetworkManager/` | 不创建、不修改，只核对是否存在同名管理员配置 |
| 07　NetworkManager 主配置 | `/etc/NetworkManager/NetworkManager.conf` | 取消直接编辑，改用 `/run/NetworkManager/conf.d/90-wihotspot-<热点接口名>.conf` |
| 08　系统 DNS 配置 | `/etc/resolv.conf` | 程序不直接写入，由宿主系统管理 |

### 09–11　个人永久配置

| 文件或目录 | 原保存位置 | 本版处理方式 |
| --- | --- | --- |
| 09　个人配置目录 | 原版没有应用专用永久目录 | 新增 `~/.config/linux-wifi-hotspot/`，普通用户所有，权限 `700` |
| 10　热点配置 | `/run/user/<UID>/wihotspot.XXXXXXXX/request` 仅用于传参 | 新增 `~/.config/linux-wifi-hotspot/create_ap.conf`，权限 `600`，保存名称、口令、网卡、频段等参数，保留原传参文件 |
| 11　MAC 白名单 | `/run/user/<UID>/wihotspot.XXXXXXXX/macs` 仅用于传参 | 新增 `~/.config/linux-wifi-hotspot/hostapd.accept`，权限 `600`，启用过滤并提交时保存名单，保留原传参文件 |

启动时保留已有个人配置。保存时使用同目录下的 `.create_ap.conf.XXXXXXXX` 或 `.hostapd.accept.XXXXXXXX` 写完再替换。配置文件包含明文口令，请勿公开。首次使用请检查模板带入的热点名称、口令和网卡。

### 12–13　NetworkManager 临时配置

| 文件或目录 | 原写入位置 | 本版处理方式 |
| --- | --- | --- |
| 12　临时配置目录 | `/etc/NetworkManager/` | 改用 `/run/NetworkManager/conf.d/`，仅在需要管理热点接口时使用 |
| 13　接口规则 | `/etc/NetworkManager/NetworkManager.conf` | 新增 `/run/NetworkManager/conf.d/90-wihotspot-<热点接口名>.conf`，由 root 以 `600` 权限创建，停止或创建失败时撤销 |

接口规则从同目录的 `.wihotspot.XXXXXXXX` 发布，按实际接口名匹配。已有同名文件时停止操作，不覆盖其他配置。重载后核对接口是否处于 `unmanaged` 状态，退出时按设备号和 inode 识别本实例的规则，删除后重新加载配置。强制杀死进程或系统异常可能跳过清理。

### 14–21　挂载点与窗口临时文件

| 文件或目录 | 原完整路径 | 本版处理方式 |
| --- | --- | --- |
| 14　临时挂载点 | `/tmp/.mount_<随机名称>/` | 保留，由 AppImage 运行时挂载和卸载，实际位置随临时目录变化 |
| 15　窗口会话目录 | `/run/user/<UID>/wihotspot.XXXXXXXX/` | 保留，每个窗口独立创建，权限 `700`，正常退出时移除 |
| 16　输入法缓存 | `/run/user/<UID>/wihotspot.XXXXXXXX/immodules.cache` | 保留，窗口退出清理 |
| 17　待写入参数 | `/run/user/<UID>/wihotspot.XXXXXXXX/request.new` | 保留，写完改名为 `request`，窗口退出清理残余文件 |
| 18　热点传参文件 | `/run/user/<UID>/wihotspot.XXXXXXXX/request` | 保留，向授权后端传参，窗口退出清理 |
| 19　白名单传参文件 | `/run/user/<UID>/wihotspot.XXXXXXXX/macs` | 保留，窗口退出清理 |
| 20　授权后端白名单 | `/run/wihotspot.XXXXXXXX` | 保留，启用过滤时由 root 创建，权限 `600`，后端正常退出时删除 |
| 21　Wi-Fi 二维码 | `/tmp/wihotspot_qr.png` | 改到 `/run/user/<UID>/wihotspot.XXXXXXXX/wihotspot_qr.png`，打开二维码时生成，窗口退出时删除 |

窗口内的新文件按 `umask 077` 创建。二维码可能包含口令。退出时只处理本次窗口创建的文件，不主动清理旧版遗留的公共文件。

### 22–32　热点运行文件

| 文件或目录 | 完整路径 | 本版处理方式 |
| --- | --- | --- |
| 22　热点运行目录 | `/tmp/create_ap.<网卡名>.conf.XXXXXXXX/` | 保留，目录权限 `755`，正常停止时清理本实例目录 |
| 23　主进程编号 | `/tmp/create_ap.<网卡名>.conf.XXXXXXXX/pid` | 保留，权限 `444`，供状态查询 |
| 24　热点接口名 | `/tmp/create_ap.<网卡名>.conf.XXXXXXXX/wifi_iface` | 保留，权限 `444`，供状态查询 |
| 25　上网接口名 | `/tmp/create_ap.<网卡名>.conf.XXXXXXXX/nat_internet_iface` | 保留，NAT 模式使用 |
| 26　热点运行配置 | `/tmp/create_ap.<网卡名>.conf.XXXXXXXX/hostapd.conf` | 保留，可能包含口令，按 root 私有权限写入 |
| 27　hostapd 进程编号 | `/tmp/create_ap.<网卡名>.conf.XXXXXXXX/hostapd.pid` | 保留，供停止热点时使用 |
| 28　hostapd 控制目录 | `/tmp/create_ap.<网卡名>.conf.XXXXXXXX/hostapd_ctrl/` | 保留，随实例目录清理 |
| 29　控制套接字 | `/tmp/create_ap.<网卡名>.conf.XXXXXXXX/hostapd_ctrl/<热点接口名>` | 保留，供热点运行时控制 |
| 30　DHCP 和 DNS 配置 | `/tmp/create_ap.<网卡名>.conf.XXXXXXXX/dnsmasq.conf` | 保留，按需生成 |
| 31　dnsmasq 进程编号 | `/tmp/create_ap.<网卡名>.conf.XXXXXXXX/dnsmasq.pid` | 保留，供停止热点时使用 |
| 32　客户端 IP 租约 | `/tmp/create_ap.<网卡名>.conf.XXXXXXXX/dnsmasq.leases` | 保留，供客户端查询，随实例目录清理 |

### 33–42　共享状态和锁文件

| 文件或目录 | 完整路径 | 本版处理方式 |
| --- | --- | --- |
| 33　共享目录 | `/tmp/create_ap.common.conf/` | 保留，最后一个实例正常退出时清理 |
| 34　接口记录目录 | `/tmp/create_ap.common.conf/ifaces/` | 保留，按需创建 |
| 35　接口占用记录 | `/tmp/create_ap.common.conf/ifaces/<热点接口名>` | 保留，释放接口时移除 |
| 36　全局转发原值 | `/tmp/create_ap.common.conf/ip_forward` | 保留，供退出时恢复 |
| 37　网卡转发原值 | `/tmp/create_ap.common.conf/<上网网卡名>_forwarding` | 保留，按上网接口管理 |
| 38　网桥参数原值 | `/tmp/create_ap.common.conf/bridge-nf-call-iptables` | 保留，内核提供对应参数时保存 |
| 39　haveged 进程编号 | `/tmp/create_ap.common.conf/haveged.pid` | 保留，按需创建 |
| 40　进程锁 | `/tmp/create_ap.<PID>.lock` | 保留，查询状态也可能创建，进程正常退出时删除 |
| 41　共享锁 | `/tmp/create_ap.all.lock` | 保留，允许跨实例留存 |
| 42　iptables 系统锁 | `/run/xtables.lock` | 保留，由宿主工具管理 |

### 43–54　系统网络功能和权限

| 功能 | 完整路径或机制 | 本版处理方式 |
| --- | --- | --- |
| 43　全局 IPv4 转发 | `/proc/sys/net/ipv4/ip_forward` | 保留，停止时按原机制恢复 |
| 44　网卡 IPv4 转发 | `/proc/sys/net/ipv4/conf/<上网网卡名>/forwarding` | 保留，停止时按原机制恢复 |
| 45　网桥防火墙参数 | `/proc/sys/net/bridge/bridge-nf-call-iptables` | 保留，按原机制处理 |
| 46　防火墙规则 | `iptables` | 保留，停止时撤销本程序添加的规则 |
| 47　虚拟无线接口 | `/sys/class/net/<热点接口名>/` | 保留，停止时移除本次创建的虚拟接口 |
| 48　无线网卡控制 | `$APPDIR/usr/bin/iw` | 保留 |
| 49　热点服务 | `$APPDIR/usr/bin/hostapd` | 保留 |
| 50　DHCP 和 DNS 服务 | `$APPDIR/usr/bin/dnsmasq` | 保留 |
| 51　系统授权 | `/usr/bin/pkexec` | 保留，授权后进入独立后端 |
| 52　图形界面 | `$APPDIR/usr/bin/wihotspot-gui` | 保留官方 GUI，以普通用户运行 |
| 53　中文输入 | Fcitx5、IBus | 保留会话输入法支持 |
| 54　深色主题 | `Adwaita:dark` | 保留官方主题 |

### 55–56　仓库说明文档

| 文档 | 仓库相对路径 | 本版处理方式 |
| --- | --- | --- |
| 55　应用说明 | `linux-wifi-hotspot/README.md` | 记录 56 项路径、修改去向、目录数量、权限和清理条件 |
| 56　[模板差异](./docs/template-deviations.md) | `linux-wifi-hotspot/docs/template-deviations.md` | 记录个人配置、路径适配、二维码和 NetworkManager 的处理依据 |

## 打包

[构建工作流](../.github/workflows/build.yml) 的 `build_linux_wifi_hotspot` 使用 Ubuntu 24.04 原生运行器。工作流先在该运行器上安装满足官方 DEB 版本要求的 [libpng 运行库和开发包](./docs/hardcoded.md)，用户无需为此升级宿主机的 glibc。手动构建时选择 `linux-wifi-hotspot/build_linux-wifi-hotspot.sh`。

[构建脚本](./build_linux-wifi-hotspot.sh) 通过公共入口下载并校验 [GitHub 最新正式版](https://github.com/lakinduakash/linux-wifi-hotspot/releases/latest) 的 amd64 DEB，在构建环境安装并按原始目录解包。版本取自同一份 DEB 的 `Version`。保留原图标，修正桌面启动路径，在依赖扫描前加入发行版的 `hostapd`、`dnsmasq`、`iw` 和 GTK 3 输入模块。

根 `AppRun` 启动包内 `usr/bin/wihotspot`，由它区分普通界面和授权后端。第二次 linuxdeploy 使用 GTK 插件部署，保留插件实际生成的 hook 和入口包装。官方 appimagetool 使用 Type 2 runtime 将同一 AppDir 封装为最终产物。版本记录和发布沿用仓库公共流程。

## 核对记录

2026-12-20 对照上游 v5.0.0 的 DEB、界面调用方式和热点脚本核对了打包路径。

2026-12-20 在 `2708d61` 基础上调整运行路径。原版仅暂存窗口参数，界面仍使用固定配置和二维码路径，后端直接编辑 NetworkManager 主配置。本次通过 [窗口入口](./patches/wihotspot.sh)、[授权适配](./patches/authorize.sh)、[界面路径库](./patches/gui-paths.c)、[应用准备](./patches/prepare_appimage.sh) 和 [临时设备规则](./patches/networkmanager.sh) 分开处理个人配置和运行文件。已核对源码和脚本语法。

2026-12-20 旧版 AppImage 实机启动时提示 ``version `GLIBC_2.43' not found``，界面未打开。Ubuntu 26.04 构建带入的 `libglib-2.0.so.0` 和 `liblcms2.so.2` 触发报错，静态检查还发现 `libgnutls.so.30` 有相同要求。官方 GUI 所需的最高 GLIBC 符号版本为 2.38。改用 Ubuntu 24.04 收集依赖，保留官方 GUI 和原有热点行为。

- [模板差异与后端授权](./docs/template-deviations.md)
- [固定配置依据](./docs/hardcoded.md)

## 实机验证

### 2026-12-20：用户实机验证通过

用户已确认 Linux WiFi Hotspot `v5.0.0` 实机验证通过。

| 实测项目 | 通过结果 |
| --- | --- |
| AppImage 启动 | 调整构建环境后，图形界面正常打开，旧包的 `GLIBC_2.43` 报错已消失。 |
| 界面和中文输入 | 深色主题显示正常，SSID 输入框可以输入中文。 |
| 图形授权 | 通过系统 `pkexec` 授权完成热点状态查询、创建和停止。 |
| 单网卡共享 | 两个接口均选择同一无线网卡，频段保持 `Auto`。热点与上网连接共用 2.4 GHz 信道，通过 NAT 共享网络。 |
| 二维码和手机连接 | `Open QR` 正常显示二维码。手机连接热点并完成 WPA 握手后，可以访问视频网站。 |
| 停止热点 | 点击 `Stop` 后热点停止，日志显示 `Doing cleanup.. done`。 |

#### 运行观察

- 本次在 5 GHz 信道 36 上创建热点时提示 `Your adapter can not transmit to channel 36, frequency band 5GHz.`。将电脑的上网连接切换到 2.4 GHz 后，保留 `Auto` 设置即可启动热点。
- 启动时出现 `WARN: Low entropy detected`，随后日志显示 `AP-ENABLED`，手机成功连接。
- 本次点击 `Stop` 后共出现三次授权请求。停止命令完成和热点进程退出各触发一次状态查询，连同停止操作共调用三次 `pkexec`。
