# Virt Manager AppImage

## 用途与产物

将 [Virt Manager](https://virt-manager.org/)、libvirt、QEMU 和 SPICE 封装为一个 x86_64 的 `virt-manager.AppImage`。默认用普通用户打开包内的 `qemu:///session`，通过图形界面或命令行管理本地虚拟机。也可以单独启动 QEMU、处理磁盘镜像或连接远程桌面。设计目标是宿主无需另装这四个组件。

**当前状态**　Virt Manager 5.1.0 已通过 [Linux 实机验证](#实机验证)。通过包内用户会话导入已有的 QCOW2 镜像后，Windows 10 正常进入桌面。

## 技术栈

- Virt Manager 使用 Python、GTK 3 和 libvirt。
- 虚拟化组件包括 QEMU/KVM、SPICE、UEFI 固件、virtiofsd、swtpm 和 dnsmasq。Bubblewrap 为包内程序提供独立的挂载命名空间。
- 构建架构：x86_64。
- 打包环境：统一的 Arch Linux 容器，使用现有的标准 matrix，无需为本项目增加特权容器和 FUSE 设备映射。
- 许可证：保留原有 [LICENSE](./LICENSE)，包内组件各自适用其上游许可证。

## 打包方式

[构建脚本](./build_virt-manager.sh)采用 [quick-sharun 的 Arch 原生模板](../Templates/quick-sharun/arch-native.sh)。在 GitHub Actions 的 Arch 容器中通过公共入口安装 [virt-manager](https://archlinux.org/packages/extra/any/virt-manager/) 和配套软件包，直接收集 `/usr/bin/virt-manager`、Bubblewrap、GTK 3 输入模块、`remote-viewer` 以及 QEMU 的程序、模块和数据目录。桌面入口、图标和版本均取自这次安装。

Python 界面会通过 libvirt 调用独立的服务和 QEMU 后端。脚本按已安装软件包的依赖和文件清单组装运行目录，保留驱动、固件及桌面资源的安装路径。启动 hook 先识别命令。独立工具直接通过 sharun 运行。启动图形界面或 libvirt 管理命令时，Bubblewrap 将这套目录映射到包内的 `/usr`，再运行[用户会话脚本](./virt-manager-session.sh)。

[pkgforge-dev 的打包脚本](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/9440bc1d16a7ab35e6afce33e555e6986951e8a3/make-appimage.sh)仅用于核对组件。上游希望在一个文件里提供虚拟化依赖，选择具体命令的原因官方未说明。本仓库自行组装 AppDir，不下载其应用成品，也不沿用 RunImage、特权容器或构建期启动优化。详见[上游差异](./docs/pkgforge-differences.md)、[模板差异](./docs/template-deviations.md)和[固定配置](./docs/hardcoded.md)。

在 [Build AppImages](../.github/workflows/build.yml) 中选 `virt-manager/build_virt-manager.sh`。成功后发布固定附件 `virt-manager.AppImage`，用 `dist/version.txt` 更新 `software_versions.json` 中的 `virt-manager` 条目。

每次构建从 Arch 容器中实际安装的 `virt-manager` 读取软件版本，去掉 Arch 的 epoch 和包修订号。封装时将同一版本写入桌面入口的 `X-AppImage-Version` 和 `dist/version.txt`。后续构建安装到新版本时，这两处会一起更新，已下载的 AppImage 保持原样。

## 使用

在 Linux 终端进入 AppImage 所在目录，以普通用户执行。

```bash
# 添加执行权限。
chmod +x virt-manager.AppImage

# 启动 Virt Manager。
./virt-manager.AppImage
```

### 命令行入口

在 Linux 终端进入 AppImage 所在目录，将命令名放在文件名后面。也可以用同名软链接直接调用各命令。

```bash
# 列出包内用户会话中的所有虚拟机。
./virt-manager.AppImage virsh list --all

# 查看磁盘镜像工具的版本。
./virt-manager.AppImage qemu-img --version

# 查看默认模拟器的版本。
./virt-manager.AppImage qemu --version

# 查看远程查看器的版本。
./virt-manager.AppImage remote-viewer --version
```

| 入口 | 用途 |
| --- | --- |
| `virt-manager` | 打开图形界面。直接运行 AppImage 时默认使用这个入口。 |
| `virsh`、`virt-install`、`virt-clone`、`virt-xml` | 管理、创建、克隆虚拟机或编辑配置。默认与图形界面共用包内的 `qemu:///session`。 |
| `qemu`、`qemu-system-x86_64` | 直接启动 x86_64 模拟器。`qemu` 后也可以接工具名，例如 `qemu qemu-img --version`。 |
| `qemu-img`、`qemu-io` | 处理磁盘镜像或执行磁盘 I/O 操作。 |
| `remote-viewer` | 连接已有的 SPICE 或 VNC 桌面。 |

QEMU 工具和 `remote-viewer` 保留终端的当前目录，不启动管理界面或 libvirt 服务。四个管理命令在主目录或用户运行目录下保留当前路径，从其他位置调用时以包内的 `/` 为工作目录。建议把镜像放在主目录下，并用绝对路径指定文件。

## 中文界面、输入法和主题

- 包内生成 `zh_CN.UTF-8`，携带 [Virt Manager 简体中文翻译](https://github.com/virt-manager/virt-manager/blob/v5.1.0/po/zh_CN.po)、QEMU 图形菜单使用的 `qemu.mo`、`remote-viewer` 使用的 `virt-viewer.mo`、GTK 翻译和文泉驿微米黑。界面优先使用简体中文。
- GTK 3 输入框使用包内的 Fcitx5 或 IBus 模块连接桌面上已运行的输入法。保留桌面指定的 GTK 输入模块，未指定时读取 X11 输入法标识。程序不安装或启动宿主输入法服务。虚拟机内的中文输入由客户机系统配置。
- 统一启用包内 GTK 3 自带的 `Adwaita:dark`，随包提供 Adwaita 图标。主题仅作用于管理界面，不改宿主桌面或客户机配色。

## 运行与兼容说明

- 图形入口先检查包内用户会话。没有可用连接时启动 `virtqemud`，用包内 `virsh` 确认可以连通，再打开图形界面。无需手动启动宿主服务。关闭管理窗口后，脚本等待自己启动的服务退出，不主动关闭虚拟机。
- 没有客户端连接、也没有虚拟机运行时，包内的 `virtqemud` [空闲 30 秒后可自动退出](./virt-manager-session.sh#L93-L103)。开机后首次打开或隔一段时间再打开时，重新读取文件、启动服务和建立连接可能多花一些时间，包内的 `.pyc` 不会因空闲而失效。
- SPICE 控制台默认不独占键盘和鼠标。在虚拟机里操作时，可以直接用宿主机的快捷键切换窗口或工作区。宿主机已占用的组合键不会传给虚拟机。
- 会话套接字位于 `$XDG_RUNTIME_DIR/virt-manager-appimage/libvirt/`。用户配置、缓存和数据分别保存在对应 XDG 目录下的 `virt-manager-appimage/` 子目录。宿主已有的虚拟机定义不会自动出现在这个连接里。
- 导入现有 QCOW2 前，确保原虚拟机已完全关机，核对原来的 BIOS 或 UEFI、磁盘总线和控制器。不要同时让两个实例写入同一个磁盘。打开管理器不会自动扫描、转换或压缩现有镜像。
- 宿主须允许普通用户使用 [Bubblewrap](https://man.archlinux.org/man/bwrap.1.en) 所需的用户命名空间。KVM 硬件加速还依赖内核支持和当前用户对 `/dev/kvm` 的访问权限。程序不加载内核模块、不修改用户组或宿主系统服务。
- 管理器可以读写当前用户的主目录和运行目录。独立挂载用于保持程序路径，不提供对主目录的安全隔离。主目录以外的镜像路径没有默认映射。用户会话的网络、设备直通和系统级管理权限有限，详见 [libvirt QEMU 驱动](https://libvirt.org/drvqemu.html)。

### 添加 VirtioFS 共享文件夹

1. 在虚拟机关机时打开硬件详情，选择“内存”，勾选“启用共享内存”并应用。每台虚拟机只需设置一次。
2. 选择“添加硬件 → 文件系统”，将驱动程序设为 `virtiofs`。
3. “源路径”选择宿主机主目录下要共享的文件夹，“目标路径”填写供客户机识别的共享名称。
4. 需要从虚拟机写回文件时，保持“以只读挂载方式导出文件系统”未勾选。只允许读取时勾选该项，然后点击“完成”。

包内的 libvirt 默认按当前用户和主组生成[单用户映射](./docs/hardcoded.md#virtiofs-用户映射)，无需手动编辑 XML。已有的 `<idmap>` 继续生效。Windows 客户机仍需安装 WinFsp 和 VirtIO-FS 驱动，并启动 VirtIO-FS Service。

#### 允许 Linux 普通用户写入共享目录

在本机的 `qemu:///session` 中，若 Virt Manager 将虚拟机识别为 Linux，新建或重建可写的 VirtioFS 共享时会自动启用[普通用户映射](./docs/hardcoded.md#linux-普通用户映射)。在“添加硬件”窗口直接点击“完成”即可，无需编辑 XML。客户机内仍需挂载共享目录。

宿主用户须有权写入源目录，两端用户的 UID 和主组 GID 须分别相同。符合这些条件时，客户机用户可以按宿主用户的权限修改或删除共享目录中的文件。

已保存的共享沿用原设置。若共享目录已按 `rw` 挂载，但属主和属组显示为 `root:root`、权限为 `755`，可按以下步骤启用普通用户映射。已启用的共享无需重复设置。

1. 在虚拟机关机时打开硬件详情，选中要修改的文件系统，切换到“XML”。
2. 将 `<binary>` 的 `path` 改为 `/usr/lib/virtiofsd-user`，保留其他属性和子元素。如果没有 `<binary>`，在 `<filesystem>` 内的 `<driver>` 后添加以下一行。

   ```xml
   <binary path='/usr/lib/virtiofsd-user'/>
   ```

3. 点击“应用”。启动虚拟机后，按原方式挂载共享目录。

只读共享、Windows 虚拟机和无法识别操作系统的虚拟机沿用原设置。

### 本地连接范围

本包默认使用 `qemu:///session`。启动入口没有映射宿主的 `/run/libvirt`，不能直接用它访问宿主的 `qemu:///system`。系统连接需要宿主的 libvirt 系统服务、QEMU 驱动、后端及相应权限。两种服务模式见 [libvirt 官方文档](https://libvirt.org/daemons.html)。

### 从独立的 QEMU AppImage 迁移

- [原独立包](../Archive/qemu/README.md)已归档。原来通过 `./qemu.AppImage qemu-img` 调用的工具，现在用 `./virt-manager.AppImage qemu-img` 调用，后续参数保持不变。
- 使用软链接时，将原有的 QEMU 命令和 `remote-viewer` 指向新版 `virt-manager.AppImage`。同一个命令只保留一个来源，避免旧包与新包争用 `qemu` 入口。
- 直接启动的 QEMU 实例不会自动登记到 Virt Manager 的用户会话中。KVM 加速仍依赖宿主内核和设备权限。
- 连接远程主机时，libvirt/QEMU 后端部署在远程虚拟化主机上，不要求本地安装同一套系统服务。

## 实机验证

### 2026-12-17：Python 预编译与启动速度验证

- 解包检查确认，948 个 Python 源文件均包含对应的预编译字节码，未发现缺失或多余的字节码文件。
- 用户实机验证通过，启用 Python 预编译后，Virt Manager 图形界面的启动速度明显改善。
- 保留现有字体、libvirt 用户会话和 AppImage 压缩设置。

### 2026-12-16：用户实机验证通过

用户已确认 Virt Manager `5.1.0` 实机验证通过。

| 实测项目 | 通过结果 |
| --- | --- |
| 版本信息 | 重建后的桌面入口显示 `X-AppImage-Version=5.1.0`，与关于窗口中的版本一致。 |
| 中文界面和输入法 | 管理器使用深色主题，菜单和向导显示简体中文。操作系统搜索框可以显示输入法候选词并输入中文。 |
| 用户会话与镜像导入 | 在 QEMU/KVM 用户会话中选择“导入现有磁盘映像”，通过“本地浏览”选取已有的 QCOW2 镜像，选择 Microsoft Windows 10 和用户模式联网。 |
| 启动与控制台 | 虚拟机启动后进入 Windows 10 桌面。管理器显示“运行中”，并显示虚拟机和主机的 CPU 使用率曲线。 |
| SPICE USB 设备列表 | 选择“虚拟机 → 重定向 USB 设备”后，窗口列出可选的 USB 设备。 |

#### 运行观察

- 终端曾显示 `Warning no automount-inhibiting implementation available`。随后再次打开控制台时，Windows 10 桌面正常显示。
- 虚拟机关机时，libvirt `12.10.0` 输出 `virProcessGetStatInfo:1793 : cannot parse process status data` 警告。

## 变更记录

### 2026-12-21 排查托盘电池图标偶尔消失

- 虚拟机关机后，点击 Virt Manager 的托盘图标时，旁边的电池图标曾突然消失。系统日志和崩溃记录显示，宿主机的电源管理器 `xfce4-power-manager` 在 12 月 16 日和 21 日各因段错误（`SIGSEGV`）退出一次。两次调用栈的前 10 帧一致，崩溃位置均为 `libgdk-3.so.0 + 0x8f47e`。
- 从宿主机的 GDK 库和 [GTK 3.24.52 源码](https://github.com/GNOME/gtk/blob/3.24.52/gdk/x11/gdkdevicemanager-xi2.c#L1620-L1689)看，崩溃发生在处理 X11 指针移动事件（`XI_Motion`）时。推测 GDK 没有找到发出事件的输入设备，随后在读取 `source_device->last_tool` 时解引用了空指针。
- 12 月 21 日手动重启电源管理器后，再次退出 Virt Manager 时，电池图标仍在。电源管理器的进程号没有变化，系统日志中也没有新的崩溃记录。
- 检查了提交 `db9eda2` 中的[用户会话脚本](./virt-manager-session.sh)和包内 Virt Manager 的托盘及退出逻辑，未发现主动关闭宿主机电源管理器的操作。现有证据不足以判断点击托盘图标是否触发了崩溃，暂不修改打包脚本。
- 排查时使用的 `xfce4-power-manager` 版本为 4.20.0。[4.20.1 发布说明](https://mail.xfce.org/pipermail/xfce-announce/2026-July/001681.html)未列出与这两次崩溃相符的修复。

### 2026-12-18 新建 Linux 可写共享时自动选择普通用户映射

- 原先每次添加共享都要手动编辑 XML 才能启用普通用户映射。[构建脚本](./build_virt-manager.sh#L180-L181)在预编译前应用[界面补丁](./patches/virtiofs-linux-user.patch)，让 XML 预览和“完成”按钮使用同一套选择条件。
- 补丁只影响本机用户会话中新建的 Linux 可写 VirtioFS 共享，保留已有设备和自定义路径。补丁匹配、语法和模拟条件检查均已通过，未在虚拟机中测试读写。

### 2026-12-18 为 Linux 客户机增加可选的 VirtioFS 普通用户映射

- 默认情况下，只有客户机的 `0:0` 映射到宿主用户和主组。宿主用户拥有的目录在 Linux 客户机中显示为 `root` 所有，权限为 `755` 时普通用户无法写入。
- [构建脚本](./build_virt-manager.sh#L177-L178)新增独立入口 [virtiofsd-user.sh](./virtiofsd-user.sh)，仅对选用该入口的共享转换 UID 和 GID。默认入口和挂载方式保持不变。本次仅做静态检查，未在虚拟机中测试读写。

### 2026-12-17 补齐虚拟 TPM 初始化所需的证书工具

- 使用 `virt-install` 创建带 TPM 2.0 的虚拟机时，`swtpm_localca` 找不到 `certtool`，导致虚拟机在进入系统安装界面前启动失败。详见[原始报错和路径依据](./docs/hardcoded.md#虚拟-tpm-证书)。
- 构建脚本现将 `certtool` 收入包内的 `/usr/bin`，并在封装前检查它和虚拟 TPM 工具的执行权限。在 Linux 实机上，已使用 `virt-install` 创建启用 UEFI 和 TPM 2.0 的虚拟机，并成功安装 Windows 11。

### 2026-12-17 预编译 Python 模块

- 包内的 `/usr` 以只读方式挂载，Python 无法把首次导入时生成的字节码写回模块目录。构建时[预编译标准库、第三方依赖和 Virt Manager 模块](./build_virt-manager.sh#L183-L184)，将 `.pyc` 与源码一起打包，减少启动时重复编译的开销。
- 在隔离环境中验证了[字节码加载和源码路径](./docs/template-deviations.md#python-字节码)。[用户实机验证](#实机验证)确认，主窗口启动速度明显改善。

### 2026-12-16 补回独立启动 QEMU 时使用的简体中文翻译

- 合并后的包只在 `runtime/usr/share/locale/` 下保留了 `qemu.mo`。独立启动 QEMU 时，程序不进入这套运行环境。
- 构建时将同一份翻译[复制到外层目录](./build_virt-manager.sh#L40-L41)，供 QEMU 的 GTK 菜单使用。原有的用户会话和翻译文件保持不变。

### 2026-12-16 合并 QEMU 工具和远程查看器

- 标准模板没有为同一应用区分独立工具和 libvirt 用户会话。沿用现有启动 hook，按软链接名或首个参数选择[命令行入口](#命令行入口)。管理命令直接返回执行结果，无需等待服务空闲退出。
- 独立包的 QEMU 显示模块、数据目录和 `remote-viewer` 简体中文翻译随本包一起收集。统一发布 `virt-manager.AppImage`，版本仍取自 `virt-manager`。

### 2026-12-16 支持为 VirtioFS 共享文件夹自动生成用户映射

- 添加共享文件夹后，虚拟机曾因包内缺少 `/etc/subuid` 而无法启动。启动 hook 现将两个空文件只读挂载到包内，宿主机的同名文件保持不变。详见[路径依据和原始报错](./docs/hardcoded.md#virtiofs-用户映射)。
- 手动设置映射后，Windows 10 已能访问共享盘并写入文件。删除共享设备后，通过图形界面重新添加共享目录，无需手动编辑 XML，Windows 10 即可识别 `Downloads (Z:)`。

### 2026-12-16 关闭 SPICE 控制台对键盘和鼠标的自动独占

- 虚拟机窗口获得焦点后，SPICE 会捕获键盘，导致宿主机的部分快捷键失效。实机反馈显示，调整后可在虚拟机窗口内调出宿主机的窗口切换器。
- [用户会话脚本](./virt-manager-session.sh#L122-L126)现在会在启动管理界面前设置 `SPICE_NOGRAB=1`。从终端或应用菜单启动时都无需手动添加该变量。详见[启动顺序和设置依据](./docs/template-deviations.md#专属处理)。

### 2026-12-16：修复桌面入口版本显示为 UNKNOWN

- 解包后发现 `virt-manager.desktop` 的版本为 `UNKNOWN`，而程序自身显示 5.1.0。`build_virt-manager.sh` 读取了软件版本，但没有将这个变量导出给封装工具。
- 在最终封装前加入 `export VERSION`，沿用已有版本来源和固定附件名。详见[版本传递说明](./docs/template-deviations.md#桌面入口版本)。

### 2026-12-16：移除导致构建失败的网桥工具依赖

- 提交 `62c6148` 的[构建日志](https://github.com/newyorkthink/linux-packaging/actions/runs/49718420391/job/153155865450)显示，`bridge-utils` 来自 AUR。配方下载源码时两次收到 HTTP 404，构建在依赖安装阶段退出。
- 当前 `qemu:///session` 使用的用户态网络无需 `brctl`。`build_virt-manager.sh` 已从安装和运行依赖清单中移除 `bridge-utils`，同时从文件筛选条件中移除 `brctl`。保留 QEMU 和 libvirt 的运行依赖。
- 依赖来源和报错原文见[依赖安装故障记录](./docs/template-deviations.md#网桥工具下载失败)。

### 2026-12-16：改用 Arch 官方包自行封装

- `2a3b361` 仍以第三方 AppImage 为底稿，运行环境和版本都取自该成品。按仓库新规则，`build_virt-manager.sh` 改用官方软件包和 quick-sharun，按依赖清单组装文件并保留 SPICE 客户端库与 QEMU 显示模块检查。版本改取已安装的 `virt-manager` 软件包。
- `virt-manager-session.sh` 保留普通用户会话、连接检查和退出逻辑。构建脚本提供中文资源、输入模块及官方图标，启动时保留桌面输入法连接并启用 Adwaita 深色主题。
- 本次完成脚本静态核对。以下记录中的 RunImage 和第三方成品仅描述当时的实现。

### 2026-12-16：移除依赖 FUSE 的构建期启动优化

- [构建日志](https://github.com/newyorkthink/linux-packaging/actions/runs/49714496774/job/153142892665)显示，`bd9ee78` 已完成上游包下载、校验、解包和组件检查，在最终封装时报告 `error: FUSE is not available: /dev/fuse is missing`。
- `build_virt-manager.sh` 沿用了上游的 `OPTIMIZE_LAUNCH=1`。已移除该设置，继续使用标准 Arch 容器，不增加容器权限。详见[封装故障记录](./docs/template-deviations.md#构建期启动优化)。

### 2026-12-16：恢复构建并改用包内 libvirt 用户会话

- 归档前的版本可打开界面，但请求宿主的系统套接字时失败。原打包方案基于 [f494702](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/f494702afdac4b018374fc86331f0b38293b388b/make-appimage.sh)。上游 2026-09-01 发布的 x86_64 AppImage 约 268 MiB。
- 以本仓库 `87f3d37` 为基线，从归档恢复目录并保留许可证。新版复用上游成品，改为在包内建立独立的用户会话，不再默认请求系统套接字。
- 已核对 [上游成功构建](https://github.com/pkgforge-dev/virt-manager-AppImage/actions/runs/46806511600)、[上游入口](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/9440bc1d16a7ab35e6afce33e555e6986951e8a3/make-appimage.sh#L77)和 libvirt 会话机制。旧版实机结果仅对应原入口。自行封装版本的运行结果见[实机验证](#实机验证)。

### 2026-10-29：暂停构建

当时确认不再使用，目录移入归档，停止构建和发布，未指定替代项目。

### 2026-09-13：接入统一 AppImage 工作流

- 评估对象：`pkgforge-dev/virt-manager-AppImage` 提交 `f494702afdac4b018374fc86331f0b38293b388b`、构建脚本、workflow、最新 Release 和最近 Actions。
- 已确认结论：上游使用 RunImage 构建完整根文件系统，再由 quick-sharun 生成最终 AppImage；2026-09-01 定时构建成功，最近多数定时构建成功。
- 修改文件：`virt-manager/build_virt-manager.sh`、`virt-manager/README.md`、`virt-manager/LICENSE`、`.github/workflows/build.yml`。
- 适配：保留上游完整虚拟化用户态组件和构建容器要求，改为本仓库固定资产名与统一 Release 上传；固定远程精简脚本提交以便审计。
- 已完成源码和 workflow 静态核对。

### 2026-09-13：检查本地 libvirt 连接要求

- 检查对象：当前 `build_virt-manager.sh`（Git blob `344ed5f0c2fb12a17712d3d7f8dde27deb4c4246`）、README、对应 workflow Job，以及 pkgforge-dev 原版启动配置。
- 问题现象：Linux 实机已显示图形界面，但连接 `qemu:///system` 时提示找不到 `/var/run/libvirt/virtqemud-sock`；反馈确认宿主未安装 libvirt 系统服务，且 `/run/libvirt/` 不存在。
- 证据与结论：依据真实运行反馈、两份构建脚本和 libvirt 官方文档，当前本地系统连接缺少可用的服务端；没有依据因此修改打包入口或依赖。保留现有打包方案，仅修改 `virt-manager/README.md`，说明宿主组件和适用场景。
