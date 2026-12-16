# Virt Manager 固定配置

| 位置 | 固定项 | 依据和影响 |
| --- | --- | --- |
| [程序和桌面资源](../build_virt-manager.sh#L10-L36) | `/usr/bin/virt-manager`、`virt-manager.desktop`、`256x256/apps/virt-manager.png` | 取自 [Arch 官方包](https://archlinux.org/packages/extra/any/virt-manager/files/)。收集阶段关闭启动跟踪，避免打开管理界面。 |
| [运行目录](../build_virt-manager.sh#L38-L67) | `AppDir/runtime/usr`、`AppDir/runtime/etc` | 只从所选官方包及依赖的安装清单中收集文件。保留 Python、libvirt、QEMU 及固件的目录结构，同时保留软件包的许可证。 |
| [运行组件](../build_virt-manager.sh#L69-L80) | `runtime/usr/bin`、`runtime/usr/lib` | 对照 [libvirt](https://archlinux.org/packages/extra/x86_64/libvirt/files/)、[SPICE GTK](https://archlinux.org/packages/extra/x86_64/spice-gtk/files/) 和 [QEMU SPICE](https://archlinux.org/packages/extra/x86_64/qemu-ui-spice-core/files/) 的安装路径，缺少关键组件时停止封装。 |
| [中文环境](../build_virt-manager.sh#L82-L90) | `zh_CN.UTF-8`、`zh_CN:zh`、`/app-locale` | 由包内 glibc 使用生成的 locale。隔离后 `/app-locale` 对应 `AppDir/lib/locale`。[virt-install 文件清单](https://archlinux.org/packages/extra/any/virt-install/files/)提供 `virt-manager.mo`。 |
| [VirtioFS 用户映射](../build_virt-manager.sh#L92-L95) | `/etc/subuid`、`/etc/subgid` | [启动时只读挂载](../build_virt-manager.sh#L119-L120)包内的两个空文件，供 libvirt 生成单用户映射。见[路径依据和原始报错](#virtiofs-用户映射)。 |
| [独立挂载](../build_virt-manager.sh#L97-L134) | `ld-linux-x86-64.so.2`、`shared/bin/bwrap`、`/usr`、`/etc/libvirt`、`/etc/fonts`、`/dev/kvm`、`/dev/dri` | [Bubblewrap](https://man.archlinux.org/man/bwrap.1.en) 只读映射包内程序和配置。保留当前用户主目录及运行目录的读写权限，设备访问受宿主限制。 |
| [中文输入](../virt-manager-session.sh#L17-L37) | `gtk-3.0/3.0.0/immodules.cache`、`fcitx`、`ibus` | 模块和索引路径与包内 GTK 3 一致。在切换配置目录之前读取已有的 IBus 地址。 |
| [桌面集成](../virt-manager-session.sh#L38-L68) | `virt-manager-appimage` 子目录、`0700`、`keyfile`、`Adwaita:dark` | 避免与宿主的 libvirt 会话套接字和连接列表混用。运行目录仅当前用户可访问，保留桌面总线、显示和音频服务地址。统一使用包内 GTK 3 官方深色主题和 Adwaita 图标。 |
| [用户会话](../virt-manager-session.sh#L70-L104) | `qemu:///session`、`--no-fork` | 旧版系统连接缺少宿主服务。按 [libvirt 用户会话](https://libvirt.org/drvqemu.html) 的权限模型运行。接口限定普通用户，图形进程保持在前台。 |
| [服务生命周期](../virt-manager-session.sh#L76-L104) | 就绪检查最多 100 次，间隔 0.1 秒。服务空闲超时 30 秒。 | 就绪检查只用于启动阶段。空闲退出由 [virtqemud](https://libvirt.org/manpages/virtqemud.html) 管理，运行中的虚拟机会[阻止空闲退出](https://github.com/libvirt/libvirt/blob/v12.10.0/src/qemu/qemu_process.c#L6052)。脚本不对虚拟机设置运行时限。 |
| [SPICE 控制台](../virt-manager-session.sh#L95-L99) | `SPICE_NOGRAB=1` | 控制台独占键盘时，宿主机的窗口切换快捷键无响应。在包内关闭键盘和鼠标的自动独占，无需每次启动时手动设置。 |
| [最终产物](../build_virt-manager.sh#L136-L143) | `virt-manager.AppImage`、`X-AppImage-Version`、`dist/version.txt` | 附件名与[活动清单](../../.github/appimage-apps.json)保持一致。桌面入口与版本文件共用[本次读取的软件版本](../build_virt-manager.sh#L33)，不固定版本号。 |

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
