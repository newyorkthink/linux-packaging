# Virt Manager 上游打包差异

## 核对范围

[上游仓库](https://github.com/pkgforge-dev/virt-manager-AppImage)的 [make-appimage.sh](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/9440bc1d16a7ab35e6afce33e555e6986951e8a3/make-appimage.sh)、[blank.yml](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/9440bc1d16a7ab35e6afce33e555e6986951e8a3/.github/workflows/blank.yml) 和 [README](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/9440bc1d16a7ab35e6afce33e555e6986951e8a3/README.md) 均按提交 `9440bc1d16a7ab35e6afce33e555e6986951e8a3` 记录。固定链接仅用于核查实现。应用与依赖均从 Arch 官方仓库安装。

[上游构建日志](https://github.com/pkgforge-dev/virt-manager-AppImage/actions/runs/46806511600/job/143205801618)记录了安装 virt-manager、libvirt、libvirt-python、qemu-system-x86、qemu-img、spice-gtk、qemu-ui-spice-core、edk2-ovmf 等组件。上游说明希望将依赖放在同一个 AppImage 中。除源码明确注明的部分外，下列具体命令的选择理由，官方未说明原因。

## 取舍

| 处理 | 决定 | 对应代码 | 当前依据、用途与影响 |
| --- | --- | --- | --- |
| [下载 RunImage 和安装程序](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/9440bc1d16a7ab35e6afce33e555e6986951e8a3/make-appimage.sh#L11-L43) | 仅参考所需组件，官方命令未启用 | 标准安装入口 [`"$SCRIPT_DIR/../Common/arch/install_packages.sh" "virt-manager" virt-install libvirt libvirt-python qemu-desktop qemu-tools edk2-ovmf spice-gtk swtpm virtiofsd dnsmasq osinfo-db gtk3 ibus fcitx5-gtk adwaita-icon-theme wqy-microhei bubblewrap pacman-contrib`](../build_virt-manager.sh#L13) | 上游使用 `rim-update` 和 `pac --needed --noconfirm -S "${INSTALL_PKGS[@]}"`。本仓库在 Arch 容器内安装所需程序，独立组装运行目录。 |
| [精简文件系统](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/9440bc1d16a7ab35e6afce33e555e6986951e8a3/make-appimage.sh#L44-L61) | 未启用 | 上游 `rim-shrink --all` 未启用，文件取舍见[本仓库运行目录说明](./template-deviations.md#专属处理) | 不执行上游精简脚本。按依赖和安装清单选择服务、驱动、固件及资源。 |
| [构建临时 RunImage](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/9440bc1d16a7ab35e6afce33e555e6986951e8a3/make-appimage.sh#L79-L100) | 未启用 | 上游 `rim-build -s /tmp/temp.RunImage` 未启用 | 不提取 RunDir、AppDir 或其他项目的应用成品。沿用本仓库的标准 Arch 容器，不增加构建权限。 |
| [架构与桌面资源](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/9440bc1d16a7ab35e6afce33e555e6986951e8a3/make-appimage.sh#L5-L9) | 架构沿用模板，官方资源命令未启用 | 标准步骤 [`export ARCH="$(uname -m)"`](../build_virt-manager.sh#L20)、[`export ICON="/usr/share/icons/hicolor/256x256/apps/virt-manager.png"`](../build_virt-manager.sh#L22)、[`export DESKTOP="/usr/share/applications/virt-manager.desktop"`](../build_virt-manager.sh#L24) | 图标和桌面入口来自本次安装的 Arch 官方包。上游的 `UPINFO` 和 `RIM_ALLOW_ROOT` 未启用。 |
| [包内入口](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/9440bc1d16a7ab35e6afce33e555e6986951e8a3/make-appimage.sh#L66-L77) | 官方命令未启用 | 本仓库集成 [`install -Dm755 "$SCRIPT_DIR/virt-manager-session.sh" AppDir/runtime/usr/bin/virt-manager-session`](../build_virt-manager.sh#L61) | 上游的 `RIM_AUTORUN=virt-manager` 直接启动界面。本仓库通过 [hook](../build_virt-manager.sh#L97-L134) 进入包内环境，先建立 libvirt 用户会话。 |
| [VirtioFS 用户映射](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/9440bc1d16a7ab35e6afce33e555e6986951e8a3/make-appimage.sh#L66-L77) | 本仓库自行实现 | [`install -Dm644 /dev/null AppDir/runtime/etc/subuid`](../build_virt-manager.sh#L93)、[`install -Dm644 /dev/null AppDir/runtime/etc/subgid`](../build_virt-manager.sh#L95)，由 [Bubblewrap 启动命令](../build_virt-manager.sh#L110-L133)通过 [`--ro-bind` 只读挂载](../build_virt-manager.sh#L119-L120) | 上游使用 `RIM_AUTORUN=virt-manager`，未配置这两个挂载。包内 libvirt 读取空文件后只映射当前用户和主组。手动映射已实测，自动映射待验证。见[原始报错](./hardcoded.md#virtiofs-用户映射)。 |
| [主题和进程生命周期](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/9440bc1d16a7ab35e6afce33e555e6986951e8a3/make-appimage.sh#L72-L77) | 未启用 | 上游的 `RIM_SHARE_ICONS` 和 `RIM_SHARE_THEMES` 未启用 | 不读取 RunImage 配置。包内使用 GTK 3 的 Adwaita 深色主题。关闭窗口后由[会话脚本](../virt-manager-session.sh#L97-L104)等待其启动的服务退出。 |
| [应用名、版本和输出路径](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/9440bc1d16a7ab35e6afce33e555e6986951e8a3/make-appimage.sh#L102-L104) | 官方命令未启用 | 标准步骤 [`VERSION="$("$SCRIPT_DIR/../Common/build/read_app_version.sh" pacman "virt-manager")"`](../build_virt-manager.sh#L33)、[`export OUTPATH="$SCRIPT_DIR/dist"`](../build_virt-manager.sh#L26)、[`export OUTNAME="virt-manager.AppImage"`](../build_virt-manager.sh#L28)，本仓库集成 [`export VERSION`](../build_virt-manager.sh#L137) | 不沿用上游的版本文件、`export APPNAME=virt-manager` 或相对输出目录。版本取自本次安装的应用包，输出名称固定。 |
| [启动优化](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/9440bc1d16a7ab35e6afce33e555e6986951e8a3/make-appimage.sh#L105) | 未启用 | 上游的 `export OPTIMIZE_LAUNCH=1` 未启用 | 标准容器缺少采集启动数据所需的 FUSE 设备，见[封装故障记录](./template-deviations.md#构建期启动优化)。 |
| [最终封装](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/9440bc1d16a7ab35e6afce33e555e6986951e8a3/make-appimage.sh#L106) | 与标准步骤相同 | [`quick-sharun --make-appimage`](../build_virt-manager.sh#L140)，公共入口 [`"$SCRIPT_DIR/../Common/build/save_appimage_version.sh" "dist/virt-manager.AppImage" "$VERSION" dist/version.txt`](../build_virt-manager.sh#L143) | 封装由本仓库收集和组装的 AppDir，成功后写入实际版本。 |

上游构建日志曾记录安装 `bridge-utils`。本仓库的普通用户会话不调用 `brctl`，未采用这项依赖。来源变化和移除依据见[网桥工具下载失败](./template-deviations.md#网桥工具下载失败)。

本仓库自行封装的 AppImage 在 Linux 上的运行结果见[实机验证](../README.md#实机验证)。
