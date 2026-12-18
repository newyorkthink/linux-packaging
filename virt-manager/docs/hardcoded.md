# Virt Manager 固定配置

| 位置 | 固定项 | 依据和影响 |
| --- | --- | --- |
| [程序和桌面资源](../build_virt-manager.sh#L10-L36) | `/usr/bin/virt-manager`、`virt-manager.desktop`、`256x256/apps/virt-manager.png` | 取自 [Arch 官方包](https://archlinux.org/packages/extra/any/virt-manager/files/)。收集阶段关闭启动跟踪，避免打开管理界面。 |
| [独立工具](../build_virt-manager.sh#L35-L41) | `/usr/bin/qemu-*`、`/usr/lib/qemu/*.so`、`/usr/share/qemu`、`/usr/bin/remote-viewer` | 沿用[原独立包](../../Archive/qemu/build_qemu.sh#L35-L39)的收集范围。[virt-viewer](https://archlinux.org/packages/extra/x86_64/virt-viewer/files/) 提供 `remote-viewer`，翻译文件名为 `virt-viewer.mo`，收集后补到 `share/locale/zh_CN/LC_MESSAGES/`。 |
| [QEMU 菜单翻译](../build_virt-manager.sh#L40-L41) | `AppDir/share/locale/zh_CN/LC_MESSAGES/qemu.mo` | 合并后解包检查时，包内只有 `AppDir/runtime/usr/share/locale/zh_CN/LC_MESSAGES/qemu.mo`。[独立入口](../build_virt-manager.sh#L120-L125)直接运行 QEMU，未挂载 `runtime/usr`。因此从构建环境的 `/usr/share/locale/zh_CN/LC_MESSAGES/qemu.mo` 再复制一份到外层翻译目录。 |
| [运行目录](../build_virt-manager.sh#L43-L72) | `AppDir/runtime/usr`、`AppDir/runtime/etc` | 只从所选官方包及依赖的安装清单中收集文件。保留 Python、libvirt、QEMU 及固件的目录结构，同时保留软件包的许可证。 |
| [运行组件](../build_virt-manager.sh#L74-L85) | `runtime/usr/bin`、`runtime/usr/lib` | 对照 [libvirt](https://archlinux.org/packages/extra/x86_64/libvirt/files/)、[SPICE GTK](https://archlinux.org/packages/extra/x86_64/spice-gtk/files/) 和 [QEMU SPICE](https://archlinux.org/packages/extra/x86_64/qemu-ui-spice-core/files/) 的安装路径，缺少关键组件时停止封装。 |
| [中文环境](../build_virt-manager.sh#L87-L95) | `zh_CN.UTF-8`、`zh_CN:zh`、`/app-locale` | 由包内 glibc 使用生成的 locale。隔离后 `/app-locale` 对应 `AppDir/lib/locale`。[virt-install 文件清单](https://archlinux.org/packages/extra/any/virt-install/files/)提供 `virt-manager.mo`。 |
| [VirtioFS 用户映射](../build_virt-manager.sh#L97-L100) | `/etc/subuid`、`/etc/subgid` | [启动时只读挂载](../build_virt-manager.sh#L160-L161)包内的两个空文件，供 libvirt 生成单用户映射。见[路径依据和原始报错](#virtiofs-用户映射)。 |
| [Linux 普通用户映射](../build_virt-manager.sh#L177-L178) | `/usr/lib/virtiofsd-user`、`/usr/lib/virtiofsd` | [独立入口](../virtiofsd-user.sh)只供指定的共享使用，校验单用户映射后调用包内原程序。见[参数和权限范围](#linux-普通用户映射)。 |
| [命令分派](../build_virt-manager.sh#L104-L139) | `ARG0`、首个参数、`$APPDIR/bin` | 先识别软链接名，再识别直接传入的命令名。`qemu` 默认调用 `qemu-system-x86_64`。独立工具保留工作目录，管理命令仅在 `$HOME` 和 `$XDG_RUNTIME_DIR` 内沿用当前路径。 |
| [独立挂载](../build_virt-manager.sh#L140-L175) | `ld-linux-x86-64.so.2`、`shared/bin/bwrap`、`/usr`、`/etc/libvirt`、`/etc/fonts`、`/dev/kvm`、`/dev/dri` | [Bubblewrap](https://man.archlinux.org/man/bwrap.1.en) 只读映射包内程序和配置。保留当前用户主目录及运行目录的读写权限，设备访问受宿主限制。 |
| [中文输入](../virt-manager-session.sh#L17-L37) | `gtk-3.0/3.0.0/immodules.cache`、`fcitx`、`ibus` | 模块和索引路径与包内 GTK 3 一致。在切换配置目录之前读取已有的 IBus 地址。 |
| [桌面集成](../virt-manager-session.sh#L38-L68) | `virt-manager-appimage` 子目录、`0700`、`keyfile`、`Adwaita:dark` | 避免与宿主的 libvirt 会话套接字和连接列表混用。运行目录仅当前用户可访问，保留桌面总线、显示和音频服务地址。统一使用包内 GTK 3 官方深色主题和 Adwaita 图标。 |
| [用户会话](../virt-manager-session.sh#L70-L131) | `qemu:///session`、`--no-fork` | 旧版系统连接缺少宿主服务。按 [libvirt 用户会话](https://libvirt.org/drvqemu.html) 的权限模型运行。接口限定普通用户，图形进程保持在前台。 |
| [管理命令](../virt-manager-session.sh#L70-L85) | `virsh`、`virt-install`、`virt-clone`、`virt-xml` | `virsh` 来自 libvirt，其他三个命令来自 [virt-install](https://archlinux.org/packages/extra/any/virt-install/files/)。用 [LIBVIRT_DEFAULT_URI](https://libvirt.org/uri.html) 指定默认连接 `qemu:///session`。首个参数为 `-h`、`--help` 或 `--version` 时直接执行命令。 |
| [服务生命周期](../virt-manager-session.sh#L93-L131) | 就绪检查最多 100 次，间隔 0.1 秒。服务空闲超时 30 秒。 | 管理命令按需用 `--daemon` 启动服务，命令结束后立即返回。图形入口仍等待自己启动的服务退出。空闲退出由 [virtqemud](https://libvirt.org/manpages/virtqemud.html) 管理，运行中的虚拟机会[阻止空闲退出](https://github.com/libvirt/libvirt/blob/v12.10.0/src/qemu/qemu_process.c#L6052)。脚本不对虚拟机设置运行时限。 |
| [SPICE 控制台](../virt-manager-session.sh#L122-L126) | `SPICE_NOGRAB=1` | 控制台独占键盘时，宿主机的窗口切换快捷键无响应。在包内关闭键盘和鼠标的自动独占，无需每次启动时手动设置。 |
| [Python 字节码](../build_virt-manager.sh#L183-L184) | `AppDir/runtime/usr/lib/python3.*/`、`AppDir/runtime/usr/share/virt-manager` | 前者按安装版本匹配标准库和 `site-packages`，后者包含 `virtManager` 和 `virtinst`。`-s AppDir/runtime -p /` 让 [compileall](https://docs.python.org/3/library/compileall.html#cmdoption-compileall-s) 在字节码中记录[只读挂载](../build_virt-manager.sh#L152)后的 `/usr` 路径。 |
| [最终产物](../build_virt-manager.sh#L186-L193) | `virt-manager.AppImage`、`X-AppImage-Version`、`dist/version.txt` | 附件名与[活动清单](../../.github/appimage-apps.json)保持一致。桌面入口与版本文件共用[本次读取的软件版本](../build_virt-manager.sh#L33)，不固定版本号。 |

## 虚拟 TPM 证书

首次创建虚拟 TPM 时，`swtpm_setup` 调用 `swtpm_localca` 生成本地证书。2026-12-17，使用 `virt-install` 创建带 TPM 2.0 的虚拟机时，初始化失败。解包核对发现运行目录中有 `libgnutls.so` 和 `swtpm_localca`，缺少后者调用的 `certtool`。日志中的报错原文如下。

```text
Creating root CA and a local CA's signing key and issuer cert.
Could not find certtool in PATH.
Error creating local CA's signing key and cert.
swtpm_localca exit with status 1:
An error occurred. Authoring the TPM state failed.
Error getting next filename: No child processes
```

[启动入口](../build_virt-manager.sh#L151-L174)将 `AppDir/runtime/usr` 只读挂载到 `/usr`，并将 `PATH` 设为 `/usr/bin`。即使宿主机已安装 `certtool`，包内进程也无法通过这个路径调用宿主机上的程序。

[swtpm 依赖 GnuTLS](https://archlinux.org/packages/extra/x86_64/swtpm/)，后者提供 [`/usr/bin/certtool`](https://archlinux.org/packages/core/x86_64/gnutls/files/)。[构建脚本](../build_virt-manager.sh#L54)将该文件保留在 `AppDir/runtime/usr/bin/certtool`。封装前[检查](../build_virt-manager.sh#L74-L80)它和 [swtpm 工具](https://archlinux.org/packages/extra/x86_64/swtpm/files/) `swtpm`、`swtpm_setup`、`swtpm_localca`、`swtpm_cert` 的执行权限。

## VirtioFS 用户映射

在 `qemu:///session` 中添加 VirtioFS 共享目录后，如果没有手动配置 `<idmap>`，[libvirt 会读取两个固定路径](https://gitlab.com/libvirt/libvirt/-/blob/v12.10.0/src/qemu/qemu_virtiofs.c#L380-445)。包内缺少 `/etc/subuid` 时，虚拟机在启动阶段报错。手动指定单用户映射后，虚拟机可以启动，Windows 也能访问共享目录。

构建时用 `install -Dm644` 从 `/dev/null` 创建两个空文件 `AppDir/runtime/etc/subuid` 和 `AppDir/runtime/etc/subgid`。启动时，Bubblewrap 通过 `--ro-bind` 将它们分别挂载到包内的 `/etc/subuid` 和 `/etc/subgid`，不读取或改写宿主机的同名文件。

[libvirt 解析空文件](https://gitlab.com/libvirt/libvirt/-/blob/v12.10.0/src/util/virutil.c#L1159-1208)时没有可追加的附属 ID 范围，因此只将客户机的 UID 0 和 GID 0 分别映射到当前用户的有效 UID 和 GID。[virtiofsd](https://gitlab.com/virtio-fs/virtiofsd/-/blob/v1.15.0/src/sandbox.rs#L298-420) 可以直接设置这两条映射。已有的显式映射继续生效。

2026-12-16，启动虚拟机时的原始报错如下。

```text
启动域时出错: 打开文件 '/etc/subuid' 失败: 没有那个文件或目录

Traceback (most recent call last):
  File "/usr/share/virt-manager/virtManager/asyncjob.py", line 67, in cb_wrapper
    callback(asyncjob, *args, **kwargs)
    ~~~~~~~~^^^^^^^^^^^^^^^^^^^^^^^^^^^
  File "/usr/share/virt-manager/virtManager/asyncjob.py", line 101, in tmpcb
    callback(*args, **kwargs)
    ~~~~~~~~^^^^^^^^^^^^^^^^^
  File "/usr/share/virt-manager/virtManager/object/libvirtobject.py", line 57, in newfn
    ret = fn(self, *args, **kwargs)
  File "/usr/share/virt-manager/virtManager/object/domain.py", line 1446, in startup
    self._backend.create()
    ~~~~~~~~~~~~~~~~~~~~^^
  File "/usr/lib/python3.14/site-packages/libvirt.py", line 1416, in create
    raise libvirtError('virDomainCreate() failed')
libvirt.libvirtError: 打开文件 '/etc/subuid' 失败: 没有那个文件或目录
```

## Linux 普通用户映射

[添加硬件界面的补丁](../patches/virtiofs-linux-user.patch)只在新建设备时选择入口。连接地址须为 `qemu:///session`，驱动须为 `virtiofs`，共享须允许写入且尚未指定 `binary_path`。仅当 libosinfo 将虚拟机标记为 `linux` 时，界面才会填入 `/usr/lib/virtiofsd-user`。判断依据是虚拟机配置中的操作系统类型，虚拟机名称和共享目录名不参与判断。

界面不会读取客户机内的账号。入口使用宿主用户的 UID 和主组 GID 作为客户机中的目标编号，因此两端用户的编号须分别相同。

[libvirt 按共享选择可执行文件](https://github.com/libvirt/libvirt/blob/v12.10.0/src/qemu/qemu_virtiofs.c#L427-L445)。指定 `/usr/lib/virtiofsd-user` 后，入口将 [`--print-capabilities` 查询](https://github.com/libvirt/libvirt/blob/v12.10.0/src/qemu/qemu_vhost_user.c#L398-L425)直接交给 `/usr/lib/virtiofsd`，保留原程序返回的能力列表。

启动共享时，[入口脚本](../virtiofsd-user.sh#L17-L44)检查 libvirt 传入的 [UID 和 GID 映射](https://github.com/libvirt/libvirt/blob/v12.10.0/src/qemu/qemu_virtiofs.c#L179-L193)。用户命名空间内的 UID 0 和 GID 0 必须分别映射到调用进程的有效 UID 和 GID。脚本从 Bash 的 `EUID` 和 `/proc/self/status` 的 `Gid` 行读取这两个编号。若任一编号为零，或配置中含有其他映射，脚本会拒绝启动。此入口仅支持 `namespace` 沙箱。

[启动原程序时](../virtiofsd-user.sh#L46-L49)保留文件描述符、共享路径和只读选项等参数，追加 [virtiofsd 的双向转换参数](https://gitlab.com/virtio-fs/virtiofsd/-/blob/v1.15.0/README.md#L342-389) `--translate-uid=map:<UID>:0:1` 和 `--translate-gid=map:<GID>:0:1`。其中 `0` 指用户命名空间内的编号，`1` 表示只转换一个编号。此模式与 `--posix-acl=always` 和 `--posix-acl=auto` 不兼容。

客户机中的对应用户和 root 均可使用宿主用户在共享目录内的权限。该映射不提供两者之间的访问隔离，也不会更改宿主目录的属主或权限位。设置步骤见[允许 Linux 普通用户写入共享目录](../README.md#允许-linux-普通用户写入共享目录)。
