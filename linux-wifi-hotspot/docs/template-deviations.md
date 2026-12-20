# Linux WiFi Hotspot 模板差异

采用 [GTK3 官方 DEB 模板](../../Templates/appimage/linuxdeploy-gtk-deb.sh)，使用模板预留的 `APPLICATION_PREPARE` 和 `APPLICATION_FINALIZE`。2026-12-20 按 `linux-wifi-hotspot`、`wihotspot` 和 `create_ap` 检索 pkgforge-dev，未找到对应的打包仓库。

| 阶段 | 处理及依据 |
| --- | --- |
| [工作流准备构建环境](../../.github/workflows/build.yml) | Ubuntu 26.04 的部分运行库依赖 `GLIBC_2.43`。热点任务改用 Ubuntu 24.04，在调用标准构建脚本前通过[签名仓库下载入口](../../Common/download/download_apt_repository_deb.sh)和[安装入口](../../Common/apt/install_packages.sh)一次准备同版 libpng 运行库和开发包。保留官方 DEB 的安装及原布局解包流程，详见[版本依据](./hardcoded.md)。 |
| [应用准备](../patches/prepare_appimage.sh) | 上游桌面文件和启动脚本使用宿主绝对路径。在原位置将桌面入口调整为 `Exec=wihotspot`，由同名脚本定位同目录的 `wihotspot-gui`。保留官方 ELF、图标和原始目录。 |
| 依赖收集 | [热点脚本](https://github.com/lakinduakash/linux-wifi-hotspot/blob/v5.0.0/src/scripts/create_ap) 通过命令名调用外部工具，ELF 扫描无法自动发现。将三个热点工具和 GTK 输入模块放入 AppDir 后再部署。用构建环境的 GTK 工具索引模块，运行时填入实际挂载路径。 |
| [窗口入口](../patches/wihotspot.sh) | 普通用户运行 GTK 界面。上游会向标准输出打印包含口令的命令，窗口入口丢弃该输出。缺少个人配置时用随包模板初始化，白名单单独创建。每个窗口独立保存临时参数、输入法缓存和二维码，正常退出时清理。 |
| [界面文件路径](../patches/gui-paths.c) | [上游读取器](https://github.com/lakinduakash/linux-wifi-hotspot/blob/v5.0.0/src/ui/read_config.cpp)使用固定配置路径。上游还指定了公共二维码文件名，[显示窗口](https://github.com/lakinduakash/linux-wifi-hotspot/blob/v5.0.0/src/ui/qr_ui.c)会再次按此路径读取。仅改变授权脚本无法覆盖这些调用。路径适配库通过 `fopen`、`fopen64` 和 `gtk_image_set_from_file` 处理配置、白名单和二维码，其他路径原样传递。 |
| [授权请求](../patches/authorize.sh) | [上游 GUI](https://github.com/lakinduakash/linux-wifi-hotspot/blob/v5.0.0/src/ui/h_prop.c) 分别请求保存配置和启动。仅在窗口进程的搜索路径中适配这两次调用。普通用户在个人目录内写完临时文件再替换对应配置，不执行配置内容。保存时以 NUL 分隔暂存参数，启动时通过标准输入传递。系统 `pkexec` 的命令行不包含热点口令。 |
| [热点后端](../patches/backend.sh) | 普通用户的 FUSE 挂载不保证对 root 可见。系统授权的目标是可信的原 AppImage 文件，运行时和入口也会以 root 执行。新挂载只进入后端，清除界面库环境，校验网络接口和选项，通过独立挂载下的 `create_ap` 前台运行热点。查询和停止按调用用户和 AppImage 路径过滤。 |
| [NetworkManager](../patches/networkmanager.sh) | 上游在无线接口创建前修改宿主主配置，创建失败后可能失去接口名。改为在 `/run/NetworkManager/conf.d/` 独占创建按接口匹配的 `managed=0` 设备配置。仅重载配置并核对接口状态。同名文件冲突、重载失败或等待超时均停止启动。退出后按本实例记录的设备号和 inode 核对文件，再撤销规则并重载。 |
| [最终整理](../patches/prepare_appimage.sh) | 使用公共构建环境提供的 GCC 构建应用专属路径库，通过 `patchelf` 将 `$ORIGIN/../lib/wihotspot/gui-paths.so` 设为官方 GUI 的直接依赖。缺少库时加载失败，授权后端和外部命令不继承该库。保留官方程序和标准打包流程，替换包内 `create_ap` 的 NetworkManager 函数及退出清理入口，关闭后端直接读写配置的入口。 |
| AppArmor | 上游在存在 `aa-complain` 时会尝试放宽宿主 dnsmasq 的 AppArmor 限制。仅从包内脚本移除这次调用，保留系统策略。宿主策略如拒绝操作，需处理实际拒绝原因。 |

个人配置在请求创建热点时保存，后续系统授权被取消或热点创建失败也会保留。窗口关闭不会删除个人配置。用户文件路径不会交给 root。界面适配针对已核对的上游文件调用，未对整个系统实施文件隔离。路径、权限和回收条件见 [56 项运行清单](../README.md#运行文件和系统影响)及[固定配置依据](./hardcoded.md)。

界面启动、中文输入、授权和热点启停的实际结果见 [README 实机验证](../README.md#实机验证)。
