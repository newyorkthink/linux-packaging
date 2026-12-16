# Virt Manager 模板差异

## 构建来源

- [软件官网](https://virt-manager.org/download.html)发布源码。[AUR 的 PKGBUILD](https://github.com/archlinux/aur/blob/virt-manager-git/PKGBUILD) 和 [.SRCINFO](https://github.com/archlinux/aur/blob/virt-manager-git/.SRCINFO) 的来源为 `git+https://github.com/virt-manager/virt-manager.git`，不在这里从源码构建。
- [Arch 官方包](https://archlinux.org/packages/extra/any/virt-manager/files/)有可执行入口和桌面资源。[pkgforge-dev 正式版](https://github.com/pkgforge-dev/virt-manager-AppImage/releases/latest)还包含配套服务、QEMU、SPICE 及其所在的 RunImage 文件系统，直接选用这个预编译成品。

## 专用流程

[arch-native.sh](../../Templates/quick-sharun/arch-native.sh)按系统入口收集依赖，无法从一个 Python 图形入口还原运行时调用的服务、虚拟机后端和固件布局。[appimagetool-direct.sh](../../Templates/appimage/appimagetool-direct.sh)要求预先准备好 AppDir 并通过内置程序查询版本，不覆盖从同一次上游发布取得版本、解包及修改 RunImage 启动配置的步骤。其余固定模板也没有完整 RunImage 环境的集成入口。

本项目按获准的专用流程恢复。工作流复用标准 Arch matrix，脚本使用公共的构建目录、下载、解包和版本保存入口。

1. [准备目录和上游包](../build_virt-manager.sh#L10-L31)。解析 `squashfs-root` 的真实目录，只接受本次解包生成的目录，保留原 AppRun 及配套资源。
2. [保留虚拟化组件和设置入口](../build_virt-manager.sh#L33-L55)。旧版界面请求宿主 `/var/run/libvirt/virtqemud-sock` 失败。新入口在同一根文件系统中运行包内的服务、客户端及界面。上游原来的直接启动方式未启用。
3. [建立用户会话](../virt-manager-session.sh)。隔离运行目录和配置，已有会话可用时直接复用。启动时用禁用自动拉起服务的 virsh 核对连接，避免探测命令额外启动守护进程。窗口退出后等待本实例启动的服务退出。
4. [封装和版本登记](../build_virt-manager.sh#L57-L72)。保留上游构建好的 AppDir，不执行第二次依赖扫描，不覆盖 AppRun。使用固定名称封装并在成功后保存版本。

上游安装、精简、特权容器和临时 RunImage 构建均未启用。详细命令见[上游差异](./pkgforge-differences.md)，验证状态见[应用说明](../README.md)。

## 构建期启动优化

2026-12-16，提交 `bd9ee78` 的 [Build Virt Manager](https://github.com/newyorkthink/linux-packaging/actions/runs/49714496774/job/153142892665) 在 `quick-sharun --make-appimage` 调用 appimagetool 0.7.1 时失败，日志原文如下。

```text
error: FUSE is not available: /dev/fuse is missing
  hint: OPTIMIZE_LAUNCH launches the AppImage to record a profile, which requires FUSE. Load the `fuse` kernel module, or run the container with `--device /dev/fuse --cap-add SYS_ADMIN`.
```

[上游构建脚本](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/9440bc1d16a7ab35e6afce33e555e6986951e8a3/make-appimage.sh#L105) 在[映射了 FUSE 设备的容器](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/9440bc1d16a7ab35e6afce33e555e6986951e8a3/.github/workflows/blank.yml#L24-L26)中启用 `OPTIMIZE_LAUNCH=1`。[appimagetool 的可选优化](https://github.com/pkgforge-dev/appimagetool/blob/0.7.1/README.md)会启动 AppImage 并采集文件访问数据。本仓库标准容器没有该设备，因此移除应用脚本中的开关，保留默认封装流程和原有容器权限。修改后的构建结果待验证。
