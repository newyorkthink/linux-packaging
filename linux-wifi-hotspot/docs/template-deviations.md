# Linux WiFi Hotspot 模板差异

采用 [GTK3 官方 DEB 模板](../../Templates/appimage/linuxdeploy-gtk-deb.sh)，使用模板预留的 `APPLICATION_PREPARE` 和 `APPLICATION_FINALIZE`。2026-12-20 按 `linux-wifi-hotspot`、`wihotspot` 和 `create_ap` 检索 pkgforge-dev，未找到对应的打包仓库。

| 阶段 | 处理及依据 |
| --- | --- |
| [应用准备](../patches/prepare_appimage.sh) | 上游桌面文件和启动脚本使用宿主绝对路径。在原位置将桌面入口调整为 `Exec=wihotspot`，由同名脚本定位同目录的 `wihotspot-gui`。保留官方 ELF、图标和原始目录。 |
| 依赖收集 | [热点脚本](https://github.com/lakinduakash/linux-wifi-hotspot/blob/v5.0.0/src/scripts/create_ap) 通过命令名调用外部工具，ELF 扫描无法自动发现。将三个热点工具和 GTK 输入模块放入 AppDir 后再部署。用构建环境的 GTK 工具索引模块，运行时填入实际挂载路径。 |
| [窗口入口](../patches/wihotspot.sh) | 普通用户运行 GTK 界面。上游会向标准输出打印包含口令的命令，窗口入口丢弃该输出。会话文件按私有权限创建，随窗口正常退出清理。 |
| [授权请求](../patches/authorize.sh) | [上游 GUI](https://github.com/lakinduakash/linux-wifi-hotspot/blob/v5.0.0/src/ui/h_prop.c) 分别请求保存配置和启动。仅在窗口进程的搜索路径中适配这两次调用。保存时以 NUL 分隔暂存参数，启动时通过标准输入传递。系统 `pkexec` 的命令行不包含热点口令。 |
| [热点后端](../patches/backend.sh) | 普通用户的 FUSE 挂载不保证对 root 可见。系统授权的目标是可信的原 AppImage 文件，运行时和入口也会以 root 执行。新挂载只进入后端，清除界面库环境，校验网络接口和选项，通过独立挂载下的 `create_ap` 前台运行热点。查询和停止按调用用户和 AppImage 路径过滤。 |
| 最终整理 | 上游在存在 `aa-complain` 时会尝试放宽宿主 dnsmasq 的 AppArmor 限制。仅从包内脚本移除这次调用，保留系统策略。宿主策略如拒绝操作，需处理实际拒绝原因。 |

上游的配置文件读取逻辑仍在。窗口内保存的参数不写回系统配置，也不把用户指定的配置路径交给 root。输入法、图标、界面主题和授权代理的配置边界见[固定配置依据](./hardcoded.md)。
