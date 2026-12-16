# Virt Manager 固定配置

| 位置 | 固定项 | 依据和影响 |
| --- | --- | --- |
| [构建入口](../build_virt-manager.sh#L17-L31) | `virt-manager-{version}-anylinux-x86_64.AppImage` | [上游正式版](https://github.com/pkgforge-dev/virt-manager-AppImage/releases/latest)按架构发布，标签包含构建标识。只匹配主资产，版本和摘要均动态取得。解包兼容 [uruntime](https://github.com/VHSgunzo/uruntime) 的 AppDir 链接。 |
| [运行组件](../build_virt-manager.sh#L33-L45) | `rootfs/usr/bin`、`rootfs/usr/lib` | 对照 [libvirt](https://archlinux.org/packages/extra/x86_64/libvirt/files/)、[SPICE GTK](https://archlinux.org/packages/extra/x86_64/spice-gtk/files/) 和 [QEMU SPICE](https://archlinux.org/packages/extra/x86_64/qemu-ui-spice-core/files/) 的安装路径，缺少关键组件时停止封装。 |
| [RunImage 配置](../build_virt-manager.sh#L46-L55) | `config/Run.rcfg`、`RIM_AUTORUN=virt-manager-session` | 上游原入口只启动图形程序。改用包内用户会话，保留原 AppRun。关闭宿主主题及图标共享，等待包内进程退出。 |
| [桌面集成](../virt-manager-session.sh#L10-L47) | `virt-manager-appimage` 子目录、`0700`、`keyfile`、`Adwaita` | 避免与宿主的 libvirt 会话套接字和连接列表混用。运行目录仅当前用户可访问，保留桌面总线、显示和音频服务地址。 |
| [用户会话](../virt-manager-session.sh#L49-L81) | `qemu:///session`、`--no-fork` | 旧版系统连接缺少宿主服务。按 [libvirt 用户会话](https://libvirt.org/drvqemu.html) 的权限模型运行。接口限定普通用户，图形进程保持在前台。 |
| [服务生命周期](../virt-manager-session.sh#L55-L81) | 就绪检查最多 100 次，间隔 0.1 秒。服务空闲超时 30 秒。 | 就绪检查只用于启动阶段。空闲退出由 [virtqemud](https://libvirt.org/manpages/virtqemud.html) 管理，运行中的虚拟机会[阻止空闲退出](https://github.com/libvirt/libvirt/blob/v12.10.0/src/qemu/qemu_process.c#L6052)。脚本不对虚拟机设置运行时限。 |
| [最终产物](../build_virt-manager.sh#L57-L74) | `virt-manager.AppImage`、`dist/version.txt` | 与[活动清单](../../.github/appimage-apps.json)保持一致，不锁定虚拟化组件版本。 |
