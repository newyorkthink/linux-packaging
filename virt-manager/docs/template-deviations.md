# Virt Manager 模板差异

## 构建来源

- [软件官网](https://virt-manager.org/download.html)发布源码。[AUR 的 PKGBUILD](https://github.com/archlinux/aur/blob/virt-manager-git/PKGBUILD) 和 [.SRCINFO](https://github.com/archlinux/aur/blob/virt-manager-git/.SRCINFO) 的来源为 `git+https://github.com/virt-manager/virt-manager.git`，不在这里从源码构建。
- [Arch 官方包](https://archlinux.org/packages/extra/any/virt-manager/files/)提供可直接运行的图形入口、桌面文件和图标。[virt-install](https://archlinux.org/packages/extra/any/virt-install/files/) 提供配套模块和消息翻译。安装版本由公共入口读取，第三方打包项目只用于核对组件。

## Arch 原生模板

以 [arch-native.sh](../../Templates/quick-sharun/arch-native.sh) 为底稿。基础工具、[应用安装](../build_virt-manager.sh#L10-L13)、构建目录、桌面资源、[版本读取与入口收集](../build_virt-manager.sh#L19-L36)、[最终封装和版本登记](../build_virt-manager.sh#L189-L193)沿用模板。工作流继续使用标准 Arch matrix。

## 专属处理

1. [收集入口](../build_virt-manager.sh#L29-L41)。设置 `STRACE_MODE=0`，避免收集阶段启动图形管理器。保留主程序、挂载工具和两种 GTK 3 输入模块，在同一次扫描中加入[原 QEMU 构建脚本](../../Archive/qemu/build_qemu.sh#L35-L39)的程序、模块、数据目录和 `remote-viewer`。扫描后补回 `virt-viewer.mo` 和 `qemu.mo`，分别供远程查看器和独立运行的 QEMU 使用。详见[翻译路径依据](./hardcoded.md)。
2. [组装运行目录](../build_virt-manager.sh#L43-L72)。Python 入口的动态依赖不包含 libvirt 按需调用的全部服务、驱动和 QEMU 固件。用 [pactree](https://man.archlinux.org/man/pactree.8) 解析已安装的依赖，再按 pacman 的文件清单保留所需路径。为 `virt-install` 的图形控制台保留 `virt-viewer`。放入图形入口、[用户会话脚本](../virt-manager-session.sh)、简体中文翻译，生成 GSettings、输入模块和 MIME 索引。
3. [保留组件检查](../build_virt-manager.sh#L74-L85)。检查入口、服务、后端、SPICE 客户端库和 QEMU SPICE 显示模块，路径改用本仓库组装的 `AppDir/runtime`。这些文件存在只说明已收集到相应组件。
   - 虚拟 TPM 首次生成证书时，`swtpm_localca` 通过 `PATH` 查找 `certtool`。标准模板的动态库扫描无法发现这项调用，因此在[程序筛选条件](../build_virt-manager.sh#L54)中保留 `certtool`，并将它和虚拟 TPM 工具纳入现有检查。见[证书生成失败记录](./hardcoded.md#虚拟-tpm-证书)。
4. [中文环境与启动 hook](../build_virt-manager.sh#L87-L175)。按照[仓库标准](../../anylinux_projects.md)生成中文 locale。标准模板没有区分独立工具和包内管理命令。[启动 hook](../build_virt-manager.sh#L104-L139) 在进入 Bubblewrap 前将 QEMU 工具和 `remote-viewer` 交给 sharun。图形界面和管理命令用 [Arch glibc 的加载器](https://archlinux.org/packages/core/x86_64/glibc/files/)直接执行 quick-sharun 收集到的 `shared/bin/bwrap`，避免 [sharun 的包装入口](https://github.com/pkgforge-dev/Anylinux-sharun/blob/3.12.0/src/bwrap_wrapper.rs#L63-L96) 额外挂载宿主 `/tmp` 并覆盖 `PATH`。Bubblewrap 将包内运行目录映射到 `/usr`，使程序可以使用原绝对路径。只传递用户和桌面会话需要的环境变量，重新设置包内 locale 路径，避免继承宿主库路径和语言覆盖项。保留主目录、运行目录、显示套接字以及可用的 KVM 和图形设备。
5. [管理用户会话](../virt-manager-session.sh#L11-L131)。旧界面曾因缺少宿主系统套接字而无法连接。保留独立的 XDG 目录和服务就绪检查，默认连接 `qemu:///session`。在隔离目录前保留输入法地址，启用包内 GTK 3 的 Adwaita 深色主题。管理命令复用现有会话，首次连接时用 [`virtqemud --daemon --timeout 30`](https://libvirt.org/manpages/virtqemud.html) 启动服务，避免后台服务占用命令的输入输出。会话就绪后直接执行目标命令，保留其退出状态。
6. [保留宿主机快捷键](../virt-manager-session.sh#L122-L126)。启动 hook 通过 `--clearenv` 清空继承的环境，传入包内的变量不含 `SPICE_NOGRAB`。因此在 libvirt 用户会话就绪后、启动管理界面前导出 `SPICE_NOGRAB=1`。[spice-gtk](https://github.com/daynix/spice-gtk/blob/master/src/spice-widget.c) 检测到该变量后，跳过键盘和鼠标的独占操作。
7. [为 VirtioFS 生成用户映射](../build_virt-manager.sh#L97-L100)。标准模板没有配置 libvirt 用户会话所需的附属 ID 文件。构建时在包内创建两个空文件，再由[启动 hook 只读挂载](../build_virt-manager.sh#L160-L161)。这样，未指定 `<idmap>` 的共享目录默认使用当前用户和主组，无需导入宿主机的附属 ID 范围。具体限制和报错见[固定配置](./hardcoded.md#virtiofs-用户映射)。
8. [安装可选的 Linux 普通用户映射入口](../build_virt-manager.sh#L177-L178)。标准模板不处理客户机的文件属主。为保留 Windows 共享使用的默认映射，构建时将 [virtiofsd-user.sh](../virtiofsd-user.sh) 单独安装到包内的 `/usr/lib/virtiofsd-user`，仅在指定的共享上启用[编号转换](./hardcoded.md#linux-普通用户映射)。
9. [在预编译前应用界面补丁](../build_virt-manager.sh#L180-L181)。[原版添加硬件界面](https://github.com/virt-manager/virt-manager/blob/v5.1.0/virtManager/device/fsdetails.py#L230-L239)创建文件系统时未指定服务程序。[补丁](../patches/virtiofs-linux-user.patch)只修改包内 `vmmFSDetails.build_device()`，让符合[选择条件](./hardcoded.md#linux-普通用户映射)的新共享自动使用普通用户映射，保留编辑已有设备的逻辑。若上游改动导致补丁无法匹配，构建会在预编译前停止。

[pkgforge-dev 的打包实现](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/9440bc1d16a7ab35e6afce33e555e6986951e8a3/make-appimage.sh)用于核对虚拟化组件。未启用其 RunImage、外部精简、特权容器和启动优化，未复用成品或专属命令。逐项取舍见[上游差异](./pkgforge-differences.md)，当前状态见[应用说明](../README.md)。

## Python 字节码

标准模板没有单独组装 Python 运行目录。Virt Manager 在[收集文件时](../build_virt-manager.sh#L50-L60)跳过软件包自带的 `.pyc`，启动时又将 `/usr` 只读挂载，导致每次启动都要重新编译导入的源码模块。

在[封装前](../build_virt-manager.sh#L183-L184)，用构建环境中与包内同版的 Python 运行 `compileall`。`-I` 隔离用户环境，避免外部缓存路径影响输出。每次构建都从本次收集的源码生成字节码，因此采用 [`unchecked-hash`](https://docs.python.org/3/library/py_compile.html#py_compile.PycInvalidationMode.UNCHECKED_HASH)，导入时无需重新读取源码计算哈希。源码和字节码随包一起更新。

在隔离的临时目录中，用解包后的 Python 预编译了 948 个源码文件。将目录设为只读并禁止加载器读取源码后，全部字节码均可加载，记录的源码路径均以 `/usr/` 开头。另行导入 `fractions`、`idna` 和 `virtManager` 时均未重新编译对应源码。此次验证未启动图形界面或连接 libvirt。

## 桌面入口版本

2026-12-16，Virt Manager 的关于窗口显示 5.1.0，解包后的 `virt-manager.desktop` 却包含 `X-AppImage-Version=UNKNOWN`。原脚本[读取版本](../build_virt-manager.sh#L32-L33)后仅在当前 Shell 中保存 `VERSION`，因此能写出 `dist/version.txt`，封装子进程却没有收到该值。

quick-sharun 调用的 appimagetool 0.7.1 优先从[环境变量读取版本](https://github.com/pkgforge-dev/appimagetool/blob/0.7.1/src/config.rs#L202-L216)，无可用版本时[使用 UNKNOWN](https://github.com/pkgforge-dev/appimagetool/blob/0.7.1/src/appimage.rs#L35-L37)。它会[重写桌面入口中的版本字段](https://github.com/pkgforge-dev/appimagetool/blob/0.7.1/src/desktop.rs#L55-L91)，提前修改桌面文件无法保留该值。

在[最终封装前](../build_virt-manager.sh#L186-L193)增加 `export VERSION`。继续使用[现有公共入口](../../Common/arch/get_package_version.sh)从实际安装的 Arch 软件包读取上游版本，供封装和版本登记共用。重建后的桌面入口版本见[实机验证](../README.md#实机验证)。

## 网桥工具下载失败

2026-12-16，提交 `62c6148` 的 [Build Virt Manager](https://github.com/newyorkthink/linux-packaging/actions/runs/49718420391/job/153155865450) 将应用依赖中的 `bridge-utils` 解析为唯一的 AUR 包。配方两次请求同一份源码均返回 HTTP 404，安装失败，尚未执行 quick-sharun。

```text
AUR Explicit (1): bridge-utils-1.7.1-5
curl: (22) The requested URL returned error: 404
==> ERROR: Failure while downloading https://mirrors.edge.kernel.org/pub/linux/utils/net/bridge-utils/bridge-utils-1.7.1.tar.xz
```

[libvirt 的用户态网络说明](https://libvirt.org/formatdomain.html#userspace-connection-using-slirp)指出，使用 `user` 类型网卡时，QEMU 默认通过 SLIRP 提供网络，无需创建宿主网桥。日志也记录了 `libslirp` 的安装。[用户会话入口](../virt-manager-session.sh)没有调用 `brctl`。因此从[安装清单](../build_virt-manager.sh#L13)和[运行依赖清单](../build_virt-manager.sh#L44)移除 `bridge-utils`，从[程序筛选条件](../build_virt-manager.sh#L54)移除 `brctl`。保留原有用户会话和 QEMU 网络依赖。

## 构建期启动优化

2026-12-16，提交 `bd9ee78` 的 [Build Virt Manager](https://github.com/newyorkthink/linux-packaging/actions/runs/49714496774/job/153142892665) 在 `quick-sharun --make-appimage` 调用 appimagetool 0.7.1 时失败，日志原文如下。

```text
error: FUSE is not available: /dev/fuse is missing
  hint: OPTIMIZE_LAUNCH launches the AppImage to record a profile, which requires FUSE. Load the `fuse` kernel module, or run the container with `--device /dev/fuse --cap-add SYS_ADMIN`.
```

[上游构建脚本](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/9440bc1d16a7ab35e6afce33e555e6986951e8a3/make-appimage.sh#L105) 在[映射了 FUSE 设备的容器](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/9440bc1d16a7ab35e6afce33e555e6986951e8a3/.github/workflows/blank.yml#L24-L26)中启用 `OPTIMIZE_LAUNCH=1`。[appimagetool 的可选优化](https://github.com/pkgforge-dev/appimagetool/blob/0.7.1/README.md)会启动 AppImage 并采集文件访问数据。本仓库标准容器没有该设备，因此移除应用脚本中的开关，保留默认封装流程和原有容器权限。
