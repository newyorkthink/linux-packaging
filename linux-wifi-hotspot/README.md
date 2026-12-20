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
- 当前窗口的热点参数暂存在用户私有目录，正常退出时清除，不覆盖系统的 `/etc/create_ap.conf`。下次打开需要重新填写。上游界面在组装保存请求时仍会短暂通过进程参数传递口令。
- 开启热点会影响无线接口、NetworkManager、IPv4 转发、DHCP、DNS 和防火墙。停止时请使用界面的停止按钮，等热点退出后再关闭窗口或移动文件。程序不安装系统服务或免密规则，不自动配置透明代理、IPv6 隔离或断网保护。

## 打包

[构建工作流](../.github/workflows/build.yml) 的 `build_linux_wifi_hotspot` 使用 Ubuntu 26.04 原生运行器。手动构建时选择 `linux-wifi-hotspot/build_linux-wifi-hotspot.sh`。

[构建脚本](./build_linux-wifi-hotspot.sh) 通过公共入口下载并校验 [GitHub 最新正式版](https://github.com/lakinduakash/linux-wifi-hotspot/releases/latest) 的 amd64 DEB，在构建环境安装并按原始目录解包。版本取自同一份 DEB 的 `Version`。保留原图标，修正桌面启动路径，在依赖扫描前加入发行版的 `hostapd`、`dnsmasq`、`iw` 和 GTK 3 输入模块。

根 `AppRun` 启动包内 `usr/bin/wihotspot`，由它区分普通界面和授权后端。第二次 linuxdeploy 使用 GTK 插件部署，保留插件实际生成的 hook 和入口包装。官方 appimagetool 使用 Type 2 runtime 将同一 AppDir 封装为最终产物。版本记录和发布沿用仓库公共流程。

## 核对记录

2026-12-20 对照上游 v5.0.0 的 DEB、界面调用方式和热点脚本核对了打包路径。未在宿主机运行程序。成品的入口包装、图形授权、中文输入及无线热点启停尚无实机结果。

- [模板差异与后端授权](./docs/template-deviations.md)
- [固定配置依据](./docs/hardcoded.md)
