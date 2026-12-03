# 从 i3wm AppImage 启动别的程序

本页记录通过 `i3.AppImage`（历史曾采用 `quick-sharun` 路线、现已切换为 `linuxdeploy` 路线的 X11 窗口管理器）启动外部程序时出现过的两类实际问题、源码级根因，以及**禁止再使用 `quick-sharun` 打包 `i3wm`** 的结论。某个程序只有从 `i3.AppImage` 启动才异常时，先对照本页核查，不要急着修改被启动应用的构建脚本。

---

## 一、2026-11-27 案例：脚本已标准化且 `i3` 本体未变，为何新版 `i3.AppImage` 仍导致部分外部程序异常

### 实机现象

2026-11-27 将 [i3wm/build_i3wm.sh](../../i3wm/build_i3wm.sh) 按标准模板重写并重新构建后，新版 `i3.AppImage` 本身启动、`i3 --version`（`4.25.1`）、窗口平铺与状态栏运行正常，但从新版 `i3.AppImage` 会话中启动的部分外部程序出现异常：

- 独立截图工具直接段错误退出（`segmentation fault (core dumped)`）。
- 商业终端客户端的本地会话启动时闪退。
- 重启 X11 并切回此前构建的旧版 `i3.AppImage`（同为 `4.25.1`）后，上述两项故障立即消失。

### 已核实的对比证据（排除了脚本漏改与 `i3` 版本问题）

1. **脚本差异排查**：核对标准化前后的 `git diff -- i3wm/build_i3wm.sh`，确认 20 个内置入口、依赖列表、`STARTUPWMCLASS="i3"`、`PATH_MAPPING` 及默认配置复制均完整保留，没有功能遗漏。
2. **新旧成品解包逐字节比对**：解包并对比可正常使用的旧版 `i3.AppImage`（2026-09-17 构建，约 17.0 MB）与新版 `i3.AppImage`（2026-11-27 构建，约 14.2 MB）：
   - 两版包内的 `shared/bin/i3`（`4.25.1`，`539,360` 字节）及全部 12 个 ELF 二进制完全**逐字节一致**。
   - 两版的 `.env`、`path-mapping.so`、`libxcb*` 与 `libxkbcommon*` 均未出现导致上述崩溃的缺失或变更。
   - 真正发生变化的是构建时动态拉取的上游 **`pkgforge-dev/Anylinux-sharun` 运行时版本**：旧版为 **`3.2.2`**，新版为 **`3.11.0`**。

### 源码级根因：窗口管理器通过 `execl` 派生子进程，而上游 `anylinux.so` 在 `3.2.2 → 3.11.0` 改变了 `execl` 拦截行为

- **i3 的子进程启动方式**：`i3` 作为 X11 窗口管理器，是整个桌面会话所有快捷键程序、终端、托盘工具与嵌套 AppImage 的父进程。根据上游源码 `i3/src/startup.c`，`i3` 启动外部命令固定调用 `execl("/bin/sh", "/bin/sh", "-c", command, NULL)`（`i3bar` 同样通过 `execl` 调用 `/bin/sh -c`）。
- **旧版 `Anylinux-sharun 3.2.2` 的实际行为**：`AppRun.lib` 在启动 `i3` 时会把 `XDG_CACHE_HOME` 改写为 `~/.cache/AppImage-Cache`，并设置 `PATH_MAPPING`、`GCONV_PATH`、`PERLLIB`、`GSETTINGS_SCHEMA_DIR` 等包装环境变量。`3.2.2` 版本的 `anylinux.so` 虽然拦截了 `execve` / `execvp` 等函数，但**没有拦截 `execl` / `execle` / `execlp`**。因此，在旧版 `i3.AppImage` 会话下，所有通过 `i3` 的 `execl` 启动的桌面子进程长期意外继承了改写后的环境（例如 `XDG_CACHE_HOME=~/.cache/AppImage-Cache`）。
- **新版 `Anylinux-sharun 3.11.0` 的上游改动**：上游在 2026-11-11 的 PR #56 / #57 中为 `anylinux.so` 补齐了 `execl` / `execle` / `execlp` 拦截，使 `i3` 派生子进程时开始执行环境还原，将 `XDG_CACHE_HOME` 恢复为宿主默认值（`~/.cache`），并同步引入 `SHARUN_BIN_NAME`、`HOST_KERNEL_VERSION`、包内 `dash` 与部分运行库 stub（已核对 `old-linux-kernel-compat-layer` 在较新内核上不激活）。
- **为什么标准化后仍会踩雷**：
  - 本仓库的“标准化”只统一了 `build_i3wm.sh` 的模板结构、依赖安装、工作区与版本入口，**无法冻结 `quick-sharun` 每次构建动态拉取的上游 `Anylinux-sharun` 运行时行为**。
  - 普通单一应用升级 `Anylinux-sharun` 通常只影响自己；但 `i3` 是整个桌面会话的根父进程，上游只要调整 `anylinux.so` 对 `execl` 或环境变量的拦截与恢复逻辑，就会一次性改变整棵桌面子进程树看到的运行环境与缓存路径，进而诱发对旧缓存目录或 `exec` 环境敏感的外部程序出现段错误或会话闪退。

### 最终结论与路线切换（禁用 `quick-sharun`）

- **明确禁止再用 `quick-sharun` 打包 `i3wm`**：`i3` 作为整个桌面会话的根父进程，所有终端、快捷键命令和嵌套 AppImage 都由其 `execl` 派生；`quick-sharun` 每次构建动态拉取上游 `pkgforge-dev/Anylinux-sharun`，只要上游调整运行时拦截逻辑，就会引起 `i3wm` 打包与全桌面子进程环境持续不稳定，且旧版（如 `3.2.2`）还会把 `XDG_CACHE_HOME=~/.cache/AppImage-Cache`、`SHARUN_DIR`、`PERLLIB` 与含 `/etc` 的 `XDG_DATA_DIRS` 连带透传给所有子进程（导致系统原生程序及 `linuxdeploy`、`appimagetool` 打包的 AppImage 也被迫写入 `~/.cache/AppImage-Cache`）。
- **已切换为 Ubuntu 24.04 + `linuxdeploy` 正式方案**：2026-12-03 已将原草稿正式迁入 [i3wm/build_i3wm.sh](../../i3wm/build_i3wm.sh) 与 [i3wm/patches/i3.svg](../../i3wm/patches/i3.svg)。该路线不含 `anylinux.so` / `LD_PRELOAD`，全部包内 ELF 通过 RPATH 查找随包运行库，根 `AppRun` 不导出 `LD_LIBRARY_PATH`、不改写 `XDG_CACHE_HOME` 与 `XDG_DATA_DIRS`，并在 `exec` 前显式 `unset APPDIR APPIMAGE ARGV0 OWD`。
- **切换后 `XDG_CACHE_HOME` 与宿主 `~/.cache/fontconfig` 坏缓存排查结论（2026-12-03 实机核实）**：
  - **2026-11-27 与 2026-12-03 两次两款 `Qt6` 应用崩溃的真正元凶**：实机核对确认独立截图工具与商业终端客户端均崩溃在宿主机 `libfontconfig.so.1` 的 `FcCharSetHasChar` 同一偏移处。原因是宿主 `~/.cache/fontconfig/` 中早年遗留了错版本的缓存软链接（`*-le64.cache-9 -> *-le64.cache-12`），连宿主机自带 `fc-cat` 读取对应缓存文件都会当场段错误；旧版 `quick-sharun` `i3.AppImage` 长期强行将子进程 `XDG_CACHE_HOME` 指往 `~/.cache/AppImage-Cache`，反而一直绕开并掩盖了这颗早已损坏的宿主缓存。一旦恢复正常 `~/.cache`，直接调用宿主 `libfontconfig` 的外部 `Qt6` 应用便会集中暴露该故障。
  - **验证与恢复方法**：备份移除 `~/.cache/fontconfig` 并用宿主机 `fc-cache -f` 重建纯 `.cache-9` 缓存后，两款程序（含商业终端客户端内启动 tmux 渲染字体）立即完全恢复正常，不再闪退。
  - **后续打包与换机边界**：`linuxdeploy` 版 `i3.AppImage` 本身不携带也不修改 `fontconfig` 缓存；清理坏缓存后，后续重新构建更新包或部署到干净的新电脑（只要不把旧机器损坏的 `~/.cache/fontconfig` 直接拷贝带走）均不会复现此问题。部分第三方容器软件虽可能向同一目录写入 `.cache-7` 文件，目前与 `.cache-9` 格式互相独立，不触发冲突；日后若遇宿主机字体缓存结构变更或损坏，重刷 `~/.cache/fontconfig` 即可。
  - **目录隔离边界**：
    - 从 `linuxdeploy` 版 `i3.AppImage` 启动的**普通系统程序、脚本以及 `linuxdeploy` / `appimagetool` 打包的 AppImage**，回归正常的宿主默认 `~/.cache`（不再被外层 `i3` 塞进 `~/.cache/AppImage-Cache`）；
    - 其他使用 **`quick-sharun` 打包的 AppImage**，无论从哪里启动，仍由各自自带的 `AppRun.lib` 主动将缓存放进 `~/.cache/AppImage-Cache`，不受 `i3` 改回 `linuxdeploy` 影响。
- **实机刷新与验证记录**：本地替换更新后的 `i3.AppImage` 时，正在运行的旧 `i3` 会话执行 `i3-msg restart` 仍会沿用原挂载目录，需重启系统或退出并重新进入 X11 会话才切换到新包。当前已确认实机通过，完整记录见 [i3wm 实机验证](../../i3wm/README.md#实机验证)。

---

## 二、2026-09-24 案例：WPS 从 `i3.AppImage` 直接启动时的库路径与挂载点泄漏

### 实机情况

i3 自己也是本仓库打的 AppImage。从它里面再启动另一个 AppImage，有时行，有时不行。WPS 这次的结果：

| 启动方式 | 结果 |
| --- | --- |
| 终端直接运行 `wps.AppImage` | 能开。主页、文字、演示是中文，文字稿和幻灯片里能打中文 |
| Rofi | `44ea0d4` 这版能开。用户确认下的就是这一版 |
| i3 用 `i3-msg exec` 直接跑同一个文件 | 出现过起不来 |

Rofi 能开，不能当成 i3 直接执行也没问题。其他 quick 包从同一个 i3 开过，没有这现象。WPS 特殊在它带一套自己编译的 Qt。

### 坏的时候日志是什么

先有 `awk: cannot open "1830"`。这句不是退出原因，程序还在往下跑。

接着是：

```text
qt.qpa.plugin: Could not load the Qt platform plugin "xcb" in "" even though it was found.
Cannot load library .../office6/qt/plugins/platforms/libqxcb.so: (libxkbcommon-x11.so.0: 无法打开共享目标文件：没有那个文件或目录)
```

然后 `bin/wps` 启动 `office6` 程序的那一行段错误。终端里没有 i3 这套环境，所以能开。

`QT_DEBUG_PLUGINS=1` 才会打出缺的是哪个库。没这行之前，只看到 `xcb` 插件加载失败，不够用来改。

### 原因与避坑记录

i3 这个 AppImage 启动别的程序时，会把自己的库搜索路径传下去。终端能看到的系统库，这条路径里不一定还在。WPS 的 `libqxcb.so` 要 `libxkbcommon-x11.so.0`，系统里有这份库，终端找得到，从 i3 启动时找不到，插件就加载失败。

已经试过、不要再照做的改法：

- 把整个 `AppDir/lib` 放进 `LD_LIBRARY_PATH`。这个目录里有包内的 `libc.so.6`，系统的 `bash` 和 `grep` 会加载它，报 `__pointer_chk_guard`。
- 用上级传下来的 `SHARUN_DIR` 当本包目录。那可能是 i3 的挂载点，会把本包自己的 `.mount_` 库路径丢掉。

`44ea0d4` 把 `libxkbcommon-x11.so.0`、`libxkbcommon.so.0`、`libxcb-xkb.so.1` 放进了 `office6`。2026-09-24 下载 Release 里的 `wps.AppImage` 核对过，`office6/` 和 `lib/` 里都有 `libxkbcommon-x11.so.0`。这没有消除“从 i3 直接执行有时起不来”这条记录。

---

## 三、后续维护与排查必查清单

1. **禁止将 `i3wm` 改回 `quick-sharun`**：不要因为 `4.23` 与 `4.25.1` 的版本号差或上游 `Anylinux-sharun` 临时修复某一项问题，就把 [i3wm/build_i3wm.sh](../../i3wm/build_i3wm.sh) 迁回 `quick-sharun`；桌面根父进程对 `anylinux.so` 运行时变更高度敏感，已确认会导致缓存目录连坐泄漏和子进程稳定性波动。
2. **三项不要盲目做的操作**：
   - **不要**在未排查子进程环境与 `~/.cache` 旧缓存前，擅自修改被 `i3` 启动的其他应用的构建脚本；
   - **不要**往 `i3wm` 打包 `linuxdeploy-plugin-perl` 或任何会污染子进程 `PATH` 的通用系统解释器（会劫持宿主终端与脚本）；
   - **不要**把整个 `AppDir/lib` 塞进 `LD_LIBRARY_PATH`，也不要在任何其他 AppImage 中沿用外层传下来的 `SHARUN_DIR` 或 `APPDIR`。
3. **定位单应用缺失库或缓存差异时的核对方法**：
   - 必须从 `i3` 会话直接启动复现，确认区分“旧版 `~/.cache` 残留缓存问题”与“包内缺失库问题”；
   - Qt 程序加上 `QT_DEBUG_PLUGINS=1`，看 `Cannot load library` 后面具体缺的文件名，只把缺的库放进该程序已经在用的私有库目录。
