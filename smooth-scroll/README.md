# Smooth Scroll AppImage

`smooth-scroll.AppImage` 是 [Smooth Scroll Linux](https://github.com/Wayne6530/smooth-scroll-linux) 核心守护进程的 x86_64 命令行便携包。它读取鼠标滚轮事件，通过虚拟输入设备输出平滑滚动，并读取键盘事件以响应快捷键。

## 运行方式

在 Linux 终端进入 AppImage 所在目录。确认文件来源可信后，按上游系统服务的权限运行。

```bash
# 以 root 身份在前台运行平滑滚动程序。
sudo ./smooth-scroll.AppImage

# 开启调试日志并以默认用户配置运行。
sudo ./smooth-scroll.AppImage --log-level debug
```

程序运行期间需要读取对应的 `/dev/input/event*`、独占目标鼠标并写入 `/dev/uinput`。其他程序已独占同一鼠标时，Smooth Scroll 可能无法接管该设备。桌面入口在终端中以当前账户启动，不自动提权。AppImage 不安装或启用 systemd 服务，也不修改设备权限。

若此前以普通用户运行过一次，再改用 `sudo` 启动时遇到 `Failed to open shared memory '/smooth_scroll_shm': Permission denied`，原因是上游退出时不删除该共享内存文件，且系统内核 `fs.protected_regular` 禁止 `root` 在 `/dev/shm` 中以创建模式打开属主为其他用户的已有文件。在确认没有其他 Smooth Scroll 进程运行时，清理该临时 IPC 文件后再以 `sudo` 启动即可（仅删除该临时共享内存文件，程序启动后会自动重建）：

```bash
# 删除此前普通用户运行遗留的临时共享内存文件。
rm -f /dev/shm/smooth_scroll_shm
```

若系统中同时运行了会创建虚拟输入设备的改键工具（如 `kanata`、`keyd` 等），或接入了将键盘与指针合并在同一输入节点的复合设备，Smooth Scroll 在默认的空排除列表下会独占抓取第一个发出鼠标移动或滚轮事件的节点；一旦误抓改键虚拟节点或复合键鼠节点，可能截断键盘输出甚至与改键工具互相抢占，导致鼠标和键盘同时失去响应。建议在 `~/.config/smooth-scroll/smooth-scroll.toml` 中保留 `device_filter_mode = 0`，并在 `device_filter_rules` 中排除对应的设备名称（将 `<虚拟输入设备名>` 按实际环境替换）；后续如果新增其他容易冲突的虚拟输入或复合设备，可在该列表中按同样格式自行继续补上：

```toml
# 排除指定的虚拟输入或复合设备，避免误抓键盘通道（按实际设备名替换，后续可继续追加）。
device_filter_rules = [
  { name = "<虚拟输入设备名>" },
]
```

新增设备前，可在 Linux 终端查看本机输入设备名称（复制对应 `Name="..."` 引号内的完整名称填入上方列表），修改后建议先限时 15 秒前台试跑验证键鼠正常：

```bash
# 列出所有输入设备的名称与节点类型，定位带 kbd 与 mouse 或来自改键工具的设备。
grep -E '^(N: Name=|H: Handlers=)' /proc/bus/input/devices
```

```bash
# 限时 15 秒前台试跑，超时自动退出，确认平滑滚动生效且键鼠正常。
sudo timeout -s INT 15 ./smooth-scroll.AppImage
```

如果 `kanata` 同时独占了鼠标设备（例如配置了鼠标按键映射），Smooth Scroll 会提示 `Mouse is grabbed by another client` 而无法接管鼠标。可在 `kanata` 配置的 `(defcfg ...)` 中加入 `linux-device-detect-mode keyboard-only` 使其仅接管键盘，并将相关鼠标按键触发改为键盘快捷键，即可与 Smooth Scroll 同时运行：

```lisp
(defcfg
  linux-device-detect-mode keyboard-only
)
```

在 X11 环境下平滑滚动时，如果屏幕中出现横向画面撕裂线，通常不是 Smooth Scroll 本身的问题，而是桌面合成器或显示输出未开启垂直同步所致。使用 `picom` 等独立合成器时，可在其配置文件中将 `vsync` 设为 `true`（即 `vsync = true;`）并重启合成器；也可按显卡驱动环境启用对应的防撕裂选项。

平滑滚动会把单次滚轮拆成一连串高分辨率滚动事件。如果网页插件或控件按每次事件固定增减步长（例如滚轮调节视频音量），轻拨一下就可能大幅跳变，改用键盘方向键或拖动滑块即可。在虚拟机窗口内滚动时，由于虚拟机输入通道通常只按传统整格滚轮转发，高分辨率细分事件容易出现滚动偏慢或停顿，临时停止 Smooth Scroll 即可恢复原生滚轮行为。与 `kanata` 等改键工具共存时，物理键盘已被改键工具独占，其虚拟设备又被排除，Smooth Scroll 收不到键盘事件；配置里的 `Scroll Lock` 切换、`Shift` 刹车和 `Ctrl + 滚轮` 透传缩放因此不会生效，浏览器和 Electron 应用缩放可改用 `Ctrl + =`、`Ctrl + -` 和 `Ctrl + 0`。

## 配置文件

无参数启动，或仅传入合法 `--log-level <debug|info|warn|error|critical|off>` 启动时，普通用户直接运行和通过 `sudo` 运行共用该用户的 `~/.config/smooth-scroll/smooth-scroll.toml`。仅当目标路径既不存在也不是符号链接时，AppRun 才使用包内的 `etc/smooth-scroll/smooth-scroll.toml` 创建默认配置，已有文件与符号链接均不覆盖。

通过 `sudo` 启动且调用者不是 `root` 时，AppRun 会在导出包内库路径前通过 `env` 补充 `/usr/sbin:/sbin` 调用宿主机 `runuser`，以发起 `sudo` 的用户身份处理配置，避免宿主机命令受包内运行库影响，新建文件可由该用户直接编辑。主程序仍以 `root` 身份运行。直接登录 `root` 启动或从 `root` 再次调用 `sudo` 时使用 `root` 自己的配置，原有文件不会迁移或删除。

传入 `-c` 或 `--config` 时直接使用指定路径，查看帮助（`-h` / `--help`）、版本（`-v` / `--version`）或传入其他参数时原样转发，不会创建配置文件。

## 打包方式

[Build AppImages](../.github/workflows/build.yml) 的 `build_smooth_scroll` 任务在 Ubuntu 24.04 上运行[构建脚本](./build_smooth-scroll.sh)。公共入口获取[上游最新稳定版](https://github.com/Wayne6530/smooth-scroll-linux/releases)的 Ubuntu 24.04 amd64 DEB，校验 SHA-256、包名和架构后按原布局解包。安装脚本会启用并启动服务，因此构建时只安装依赖。

主程序使用 C++17、libevdev、libudev 和 fmt。linuxdeploy 不加载框架插件，最终由官方 appimagetool 配合 Type 2 runtime 封装。产物为 `dist/smooth-scroll.AppImage`，同次 Release 的版本写入 `dist/version.txt`，发布后由该任务更新 `smooth-scroll` 版本条目。

## 核对状态

已核对上游 1.11.0 的 DEB、服务文件、配置参数与运行库依赖，来源及专属处理见[模板差异](./docs/template-deviations.md)，实测通过结论见下方[实机验证](#实机验证)。

## 实机验证

### 2026-12-23：用户实机验证通过

用户已确认 Smooth Scroll `1.11.0` 实机验证通过。

| 实测项目 | 通过结果 |
| --- | --- |
| 默认配置自动生成与加载 | 首次启动自动创建并读取 `~/.config/smooth-scroll/smooth-scroll.toml`，后续 `sudo` 启动复用同一用户配置 |
| `sudo` 前台接管与平滑滚动 | 成功接管鼠标并创建虚拟输入设备，平滑滚动生效 |
| 与 `kanata` 共存 | `smooth-scroll` 排除 `kanata` 虚拟设备且 `kanata` 设为 `keyboard-only` 后，两者可同时正常运行 |

## 修复记录

### 2026-12-22 精简 AppRun 配置写入并移除多余构建检查

[上一版脚本](https://github.com/newyorkthink/linux-packaging/blob/0b6217b6a6d07ee90e759735985e2af8e276e214/smooth-scroll/build_smooth-scroll.sh) 解包后额外加入了文件存在性检查，`AppRun` 中也堆叠了 `command -v` 判断以及临时文件、硬链接和多层回退分支。现已在 [build_smooth-scroll.sh](./build_smooth-scroll.sh) 中移除解包后额外检查，将 `runuser` 调用简化为单行 `env`，恢复最简的 `mkdir -p` 与 `set -C` 写入并保留符号链接跳过、库路径隔离、`SUDO_USER=root` 排除及合法 `--log-level` 兼容。

### 2026-12-22 隔离宿主配置初始化环境并补齐参数与写入边界

[上一版 AppRun](https://github.com/newyorkthink/linux-packaging/blob/7b7e82755a86b0df787df239d1d61165c3fc6af3/smooth-scroll/build_smooth-scroll.sh) 在导出包内 `PATH` 与 `LD_LIBRARY_PATH` 后才调用宿主 `runuser` 和 `sh`，且依赖当前 `PATH` 已含 `sbin`；同时未覆盖仅传 `--log-level` 的场景，遇到悬空软链接或并发首次启动时也会因 `set -C` 中止。现已在 [build_smooth-scroll.sh](./build_smooth-scroll.sh) 中将配置初始化提前至导出包内路径之前，排除 `SUDO_USER=root` 并补充 `/usr/sbin:/sbin` 查找 `runuser`，支持无参数及仅传合法 `--log-level` 时前置加载用户配置，改用同目录临时文件无覆盖落盘并跳过已有符号链接，同时在构建阶段核对解包后的主程序与默认 TOML。

### 2026-12-22 统一普通启动和 sudo 启动的配置路径

[原版 AppRun](https://github.com/newyorkthink/linux-packaging/blob/34a59025398c62f5b705b618eca7ca311977109f/smooth-scroll/build_smooth-scroll.sh) 直接使用进程的 `HOME`，通过 `sudo` 启动时可能另建一份 root 配置。现已在 [build_smooth-scroll.sh](./build_smooth-scroll.sh) 中将配置初始化与主程序运行分开，保留主程序的启动权限和原有参数。
