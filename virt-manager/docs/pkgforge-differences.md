# Virt Manager 上游打包差异

## 核对范围

[上游仓库](https://github.com/pkgforge-dev/virt-manager-AppImage)的 [make-appimage.sh](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/9440bc1d16a7ab35e6afce33e555e6986951e8a3/make-appimage.sh)、[blank.yml](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/9440bc1d16a7ab35e6afce33e555e6986951e8a3/.github/workflows/blank.yml) 和 [README](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/9440bc1d16a7ab35e6afce33e555e6986951e8a3/README.md) 均按提交 `9440bc1d16a7ab35e6afce33e555e6986951e8a3` 记录。固定链接用于核查实现，实际下载始终选择最新正式版。

[上游构建日志](https://github.com/pkgforge-dev/virt-manager-AppImage/actions/runs/46806511600/job/143205801618)记录了安装 virt-manager、libvirt、libvirt-python、qemu-system-x86、qemu-img、spice-gtk、qemu-ui-spice-core、edk2-ovmf 等组件。上游说明希望将依赖放在同一个 AppImage 中。除源码明确注明的部分外，下列具体命令的选择理由，官方未说明原因。

## 取舍

| 处理 | 决定 | 对应代码 | 当前依据、用途与影响 |
| --- | --- | --- | --- |
| [下载 RunImage、安装包与精简根目录](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/9440bc1d16a7ab35e6afce33e555e6986951e8a3/make-appimage.sh#L11-L61) | 原命令未启用，复用成品 | 公共入口 [`VERSION="$("$SCRIPT_DIR/../Common/github/download_tagged_release_asset.sh" --latest pkgforge-dev/virt-manager-AppImage 'virt-manager-{version}-anylinux-x86_64.AppImage' "$SCRIPT_DIR/source/virt-manager.AppImage")"`](../build_virt-manager.sh#L17) | 上游的 `rim-update`、`pac --needed --noconfirm -S "${INSTALL_PKGS[@]}"` 和 `rim-shrink --all` 已在发布前执行。不在本仓库重复下载工具、执行外部精简脚本或移除运行库。 |
| [临时 RunImage 和容器权限](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/9440bc1d16a7ab35e6afce33e555e6986951e8a3/make-appimage.sh#L79-L100) | 原命令未启用 | 公共入口 [`"$SCRIPT_DIR/../Common/archive/extract_appimage.sh" "$SCRIPT_DIR/source/virt-manager.AppImage" "$SCRIPT_DIR/source/extract"`](../build_virt-manager.sh#L19) | 上游 `rim-build -s /tmp/temp.RunImage` 后提取 RunDir。这里直接提取已发布的 AppImage，保留原 AppRun 和 rootfs，使用本仓库标准 Arch Job，不运行上游的特权构建容器。 |
| [桌面资源与环境](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/9440bc1d16a7ab35e6afce33e555e6986951e8a3/make-appimage.sh#L5-L9) | 桌面资源沿用成品，架构使用标准步骤 | [`export ARCH="$(uname -m)"`](../build_virt-manager.sh#L58) | 上游 `DESKTOP`、`ICON`、`UPINFO` 和 `RIM_ALLOW_ROOT` 设置未启用。成品已有桌面入口和图标，当前发布固定文件名。 |
| [包内入口](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/9440bc1d16a7ab35e6afce33e555e6986951e8a3/make-appimage.sh#L66-L77) | 原 `RIM_AUTORUN=virt-manager` 未启用 | 本仓库集成 [`install -Dm755 "$SCRIPT_DIR/virt-manager-session.sh" AppDir/rootfs/usr/bin/virt-manager-session`](../build_virt-manager.sh#L51)，替换命令见[下方代码](#会话配置) | 旧界面连不到宿主系统套接字。新入口先建立私有的用户会话，保留上游 RunImage 引导程序。 |
| [主题和进程生命周期](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/9440bc1d16a7ab35e6afce33e555e6986951e8a3/make-appimage.sh#L72-L77) | 宿主主题、图标覆盖未启用 | 本仓库集成见[下方代码](#会话配置) | 使用包内图标和 GTK 自带的 Adwaita。保留字体、区域数据和其他未改动的运行配置。管理窗口退出后，由服务决定何时结束会话。 |
| [应用名](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/9440bc1d16a7ab35e6afce33e555e6986951e8a3/make-appimage.sh#L103) | 直接复用 | [`export APPNAME=virt-manager`](../build_virt-manager.sh#L62) | 沿用上游应用名。 |
| [启动优化](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/9440bc1d16a7ab35e6afce33e555e6986951e8a3/make-appimage.sh#L105) | 未启用 | 上游的 `export OPTIMIZE_LAUNCH=1` 未启用 | 标准容器缺少采集启动数据所需的 FUSE 设备，见[封装故障记录](./template-deviations.md#构建期启动优化)。 |
| [版本和输出路径](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/9440bc1d16a7ab35e6afce33e555e6986951e8a3/make-appimage.sh#L102-L104) | 上游版本文件和相对输出路径未启用 | 本仓库集成 [`export VERSION`](../build_virt-manager.sh#L60)，标准步骤 [`export OUTPATH="$SCRIPT_DIR/dist"`](../build_virt-manager.sh#L64)、[`export OUTNAME="virt-manager.AppImage"`](../build_virt-manager.sh#L66) | 版本从下载资产名取得，保留包修订号，固定输出位置和文件名。 |
| [最终封装](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/9440bc1d16a7ab35e6afce33e555e6986951e8a3/make-appimage.sh#L106) | 与标准步骤相同 | [`quick-sharun --make-appimage`](../build_virt-manager.sh#L69)，公共入口 [`"$SCRIPT_DIR/../Common/build/save_appimage_version.sh" "dist/virt-manager.AppImage" "$VERSION" dist/version.txt`](../build_virt-manager.sh#L72) | 仅重新封装完整目录，成功后写入本次产物的版本。 |

## 会话配置

下列两条为本仓库对 [Run.rcfg](../build_virt-manager.sh#L53-L55) 的修改。上游的 [RunImage 配置说明](https://github.com/VHSgunzo/runimage#readme) 定义了这些开关。

```bash
# 本程序专属处理：切换到用户会话入口，禁用宿主图标和主题共享。
sed -i -e 's/^RIM_AUTORUN=virt-manager$/RIM_AUTORUN=virt-manager-session/' -e 's/^RIM_SHARE_ICONS=.*/RIM_SHARE_ICONS=0/' -e 's/^RIM_SHARE_THEMES=.*/RIM_SHARE_THEMES=0/' "$CONFIG"
# 本程序专属处理：让 RunImage 等待包内进程结束。
printf '\nRIM_WAIT_RPIDS_EXIT=1\n' >> "$CONFIG"
```

上游发布成功仅证明原包可构建。本仓库的用户会话、图形控制台和虚拟机生命周期仍需单独验收。
