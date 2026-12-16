# Virt Manager AppImage

## 用途与产物

将 [Virt Manager](https://virt-manager.org/)、libvirt、QEMU 和 SPICE 封装为一个 x86_64 的 `virt-manager.AppImage`。默认用普通用户打开包内的 `qemu:///session`，通过图形界面管理本地虚拟机。设计目标是宿主无需另装这四个组件。

**当前状态**：首次恢复构建时，最终封装因启动优化需要 FUSE 而失败。已移除这项可选优化，重新构建、发布及无宿主 libvirt 环境下的用户会话、虚拟机启动和 SPICE 控制台仍待验证。

## 技术栈

- Virt Manager：Python、GTK、libvirt。
- 虚拟化组件：QEMU/KVM、SPICE、virtiofsd、swtpm、dnsmasq、bridge-utils。
- 构建架构：x86_64。
- 打包环境：统一的 Arch Linux 容器，使用现有的标准 matrix，无需为本项目增加特权容器和 FUSE 设备映射。
- 许可证：保留原有 [LICENSE](./LICENSE)，包内组件各自适用其上游许可证。

## 打包方式

[构建脚本](./build_virt-manager.sh)从 [pkgforge-dev 最新正式版](https://github.com/pkgforge-dev/virt-manager-AppImage/releases/latest)取得已经包含完整 RunImage 环境的 AppImage。公共下载入口使用认证 API 选取 x86_64 资产，校验 SHA-256，从同一个资产名提取版本。解包后保留原 AppRun、桌面入口、图标和虚拟化组件，改由 [用户会话脚本](./virt-manager-session.sh) 在包内启动服务和管理界面。

完整根文件系统中包含多个互相调用的程序、服务、驱动和固件。现有模板无法直接处理这种布局，采用专用流程，仅在最后调用 quick-sharun 重新封装。上游只启动管理界面，未说明选择该入口的原因。本仓库不再重复执行上游的安装、精简和临时 RunImage 构建步骤。详见[上游差异](./docs/pkgforge-differences.md)、[模板差异](./docs/template-deviations.md)和[固定配置](./docs/hardcoded.md)。

在 [Build AppImages](../.github/workflows/build.yml) 中选 `virt-manager/build_virt-manager.sh`。成功后发布固定附件 `virt-manager.AppImage`，用 `dist/version.txt` 更新 `software_versions.json` 中的 `virt-manager` 条目。

## 使用

在 Linux 终端进入 AppImage 所在目录，以普通用户执行。

```bash
# 添加执行权限。
chmod +x virt-manager.AppImage

# 启动 Virt Manager。
./virt-manager.AppImage
```

## 运行与兼容说明

- 入口先检查包内用户会话。没有可用连接时启动 `virtqemud`，用包内 `virsh` 确认可以连通，再打开图形界面。无需手动启动宿主服务。关闭管理窗口后，脚本等待自己启动的服务退出，不主动关闭虚拟机。
- 会话套接字位于 `$XDG_RUNTIME_DIR/virt-manager-appimage/libvirt/`。用户配置、缓存和数据分别保存在对应 XDG 目录下的 `virt-manager-appimage/` 子目录。宿主已有的虚拟机定义不会自动出现在这个连接里。
- 导入现有 QCOW2 前，确保原虚拟机已完全关机，核对原来的 BIOS 或 UEFI、磁盘总线和控制器。不要同时让两个实例写入同一个磁盘。打开管理器不会自动扫描、转换或压缩现有镜像。
- 宿主需要支持 RunImage 使用的用户命名空间及挂载机制。KVM 硬件加速还依赖内核支持和当前用户对 `/dev/kvm` 的访问权限。程序不加载内核模块、不修改用户组或宿主系统服务。用户会话的网络、直通和系统级管理权限有限，详见 [libvirt QEMU 驱动](https://libvirt.org/drvqemu.html)。

### 可选的系统连接

**使用本地 `qemu:///system` 时，需要宿主机安装并提供可用的 libvirt 系统服务和 QEMU 后端；仅下载本 AppImage 不会自动完成这些系统配置。**

- **libvirt 系统服务及 QEMU 驱动：** 负责接收 Virt Manager 的请求、创建和管理虚拟机。只安装 libvirt 客户端库并不够。
- **宿主 QEMU 后端：** 由宿主 libvirt 服务调用。不能因为 AppImage 内包含 QEMU，就认为宿主服务会自动找到并使用包内程序。
- **软件包名称：** 以 Debian 系发行版为例，`libvirt-daemon-system` 提供常用的系统级 QEMU/libvirt 部署，`libvirt-daemon-driver-qemu` 是 QEMU 驱动，`qemu-system-x86` 是 x86 虚拟机后端；`libvirt-clients` 提供 `virsh` 等管理工具。实际依赖由发行版包管理器解析，不需要为了使用本 AppImage 再安装宿主 `virt-manager` 图形界面。
- **服务和权限：** 安装后还需按发行版配置可用的服务/socket、访问权限及所需网络。传统 `libvirtd` 使用 `/run/libvirt/libvirt-sock`，模块化 `virtqemud` 使用 `/run/libvirt/virtqemud-sock`；应与宿主实际服务模式匹配，不能把两种服务都当作必须安装和启动的项目。

软件包职责参考 [Debian libvirt-daemon-system](https://packages.debian.org/sid/libvirt-daemon-system) 与 [QEMU 驱动](https://packages.debian.org/sid/libvirt-daemon-driver-qemu)，服务模式参考 [libvirt 官方文档](https://libvirt.org/daemons.html)。

### 与 QEMU AppImage 的区别

- [QEMU AppImage](../qemu/README.md) 直接运行 QEMU，不依赖 libvirt 服务；适合已有 QEMU 启动命令、直接运行虚拟机的用法。KVM 加速仍依赖宿主内核和设备权限。
- 本包使用自己的 QEMU 和 libvirt 用户会话，不需要额外下载 QEMU AppImage。
- 连接远程主机时，libvirt/QEMU 后端部署在远程虚拟化主机上，不要求本地安装同一套系统服务。

## 变更记录

### 2026-12-16：移除依赖 FUSE 的构建期启动优化

- [构建日志](https://github.com/newyorkthink/linux-packaging/actions/runs/49714496774/job/153142892665)显示，`bd9ee78` 已完成上游包下载、校验、解包和组件检查，在最终封装时报告 `error: FUSE is not available: /dev/fuse is missing`。
- `build_virt-manager.sh` 沿用了上游的 `OPTIMIZE_LAUNCH=1`。已移除该设置，继续使用标准 Arch 容器，不增加容器权限。详见[封装故障记录](./docs/template-deviations.md#构建期启动优化)。

### 2026-12-16：恢复构建并改用包内 libvirt 用户会话

- 归档前的版本可打开界面，但请求宿主的系统套接字时失败。原打包方案基于 [f494702](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/f494702afdac4b018374fc86331f0b38293b388b/make-appimage.sh)。上游 2026-09-01 发布的 x86_64 AppImage 约 268 MiB。
- 以本仓库 `87f3d37` 为基线，从归档恢复目录并保留许可证。新版复用上游成品，改为在包内建立独立的用户会话，不再默认请求系统套接字。
- 已核对 [上游成功构建](https://github.com/pkgforge-dev/virt-manager-AppImage/actions/runs/46806511600)、[上游入口](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/9440bc1d16a7ab35e6afce33e555e6986951e8a3/make-appimage.sh#L77)和 libvirt 会话机制。旧版实机结果仅对应原入口，新版验收范围见本页顶部。

### 2026-10-29：暂停构建

当时确认不再使用，目录移入归档，停止构建和发布，未指定替代项目。

### 2026-09-13：接入统一 AppImage 工作流

- 评估对象：`pkgforge-dev/virt-manager-AppImage` 提交 `f494702afdac4b018374fc86331f0b38293b388b`、构建脚本、workflow、最新 Release 和最近 Actions。
- 已确认结论：上游使用 RunImage 构建完整根文件系统，再由 quick-sharun 生成最终 AppImage；2026-09-01 定时构建成功，最近多数定时构建成功。
- 修改文件：`virt-manager/build_virt-manager.sh`、`virt-manager/README.md`、`virt-manager/LICENSE`、`.github/workflows/build.yml`。
- 适配：保留上游完整虚拟化用户态组件和构建容器要求，改为本仓库固定资产名与统一 Release 上传；固定远程精简脚本提交以便审计。
- 已知结果：已完成源码和 workflow 静态核对；本仓库构建及实机结果待正式 Actions 和真实运行反馈确认。

### 2026-09-13：检查本地 libvirt 连接要求

- 检查对象：当前 `build_virt-manager.sh`（Git blob `344ed5f0c2fb12a17712d3d7f8dde27deb4c4246`）、README、对应 workflow Job，以及 pkgforge-dev 原版启动配置。
- 问题现象：Linux 实机已显示图形界面，但连接 `qemu:///system` 时提示找不到 `/var/run/libvirt/virtqemud-sock`；反馈确认宿主未安装 libvirt 系统服务，且 `/run/libvirt/` 不存在。
- 证据与结论：依据真实运行反馈、两份构建脚本和 libvirt 官方文档，当前本地系统连接缺少可用的服务端；没有依据因此修改打包入口或依赖。保留现有打包方案，仅修改 `virt-manager/README.md`，说明宿主组件和适用场景。
- 未确认事项：未验证安装服务后的连接、虚拟机创建与启动、用户会话模式或原版产物的实机行为；界面启动不等于全部虚拟化功能可用。本次未检查 Actions 构建结果。
