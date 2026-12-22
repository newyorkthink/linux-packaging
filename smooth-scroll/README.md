# Smooth Scroll AppImage

`smooth-scroll.AppImage` 是 [Smooth Scroll Linux](https://github.com/Wayne6530/smooth-scroll-linux) 核心守护进程的 x86_64 命令行便携包。它读取鼠标滚轮事件，通过虚拟输入设备输出平滑滚动，并读取键盘事件以响应快捷键。

## 运行方式

在 Linux 终端进入 AppImage 所在目录。确认文件来源可信后，按上游系统服务的权限运行。

```bash
# 以 root 身份在前台运行平滑滚动程序。
sudo ./smooth-scroll.AppImage
```

程序运行期间需要读取对应的 `/dev/input/event*`、独占目标鼠标并写入 `/dev/uinput`。其他程序已独占同一鼠标时，Smooth Scroll 可能无法接管该设备。桌面入口在终端中以当前账户启动，不自动提权。AppImage 不安装或启用 systemd 服务，也不修改设备权限。

## 配置文件

无参数启动时，AppRun 将包内的 `etc/smooth-scroll/smooth-scroll.toml` 复制到运行账户的 `~/.config/smooth-scroll/smooth-scroll.toml`，已有文件不覆盖。使用 `sudo` 时，配置通常位于 root 的主目录下。传入 `-c` 或 `--config` 时直接使用指定路径，查看帮助或版本也不会创建配置文件。

## 打包方式

[Build AppImages](../.github/workflows/build.yml) 的 `build_smooth_scroll` 任务在 Ubuntu 24.04 上运行[构建脚本](./build_smooth-scroll.sh)。公共入口获取[上游最新稳定版](https://github.com/Wayne6530/smooth-scroll-linux/releases)的 Ubuntu 24.04 amd64 DEB，校验 SHA-256、包名和架构后按原布局解包。安装脚本会启用并启动服务，因此构建时只安装依赖。

主程序使用 C++17、libevdev、libudev 和 fmt。linuxdeploy 不加载框架插件，最终由官方 appimagetool 配合 Type 2 runtime 封装。产物为 `dist/smooth-scroll.AppImage`，同次 Release 的版本写入 `dist/version.txt`，发布后由该任务更新 `smooth-scroll` 版本条目。

## 核对状态

已静态核对上游 1.11.0 的 DEB、服务文件、配置参数与运行库依赖。构建和实机运行尚未验证。来源及专属处理见[模板差异](./docs/template-deviations.md)。
