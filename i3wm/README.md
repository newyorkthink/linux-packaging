# i3wm AppImage

## 用途与产物

本目录在 Ubuntu 24.04 原生 runner 上通过 `linuxdeploy`（无框架插件）与官方 `appimagetool`（SquashFS Type 2）将 `i3-wm`（当前仓库版 `4.23`）、`i3status`、`suckless-tools`（仅 `dmenu` / `dmenu_path` / `dmenu_run` / `stest`）与 `xss-lock` 打包为 `dist/i3.AppImage`。锁屏程序（`i3lock` / `slock`）不随主 AppImage 打包，避免认证与权限模型冲突。

## 技术栈与打包方式

i3 为 X11 窗口管理器，主体使用 C。构建脚本 [build_i3wm.sh](./build_i3wm.sh) 以固定模板 [linuxdeploy-cli-apt.sh](../Templates/appimage/linuxdeploy-cli-apt.sh) 为底稿，通过 `Common/` 公共入口在 `ubuntu-24.04` 原生 runner 构建（不使用 Docker）。

- **明确禁止再使用 `quick-sharun` 打包 `i3wm`**：`i3` 作为整个 X11 桌面会话的根父进程，通过 `execl` 派生所有终端、脚本、桌面应用与嵌套 AppImage。上游 `pkgforge-dev/Anylinux-sharun` 运行时升级会直接改变整棵子进程树环境，极易引起打包与运行不稳定：
  - 旧版 `Anylinux-sharun 3.2.2` 未拦截 `execl`，会把 `i3.AppImage` 的 `XDG_CACHE_HOME=~/.cache/AppImage-Cache`、`SHARUN_DIR`、`PERLLIB` 与含 `/etc` 的 `XDG_DATA_DIRS` 透传给全部子进程，导致宿主原生程序以及 `linuxdeploy` / `appimagetool` 打包的应用（如截图、桌面客户端等）也被连带塞进 `~/.cache/AppImage-Cache` 并混用库/数据路径；
  - 新版 `Anylinux-sharun 3.11.0` 调整 `execl` 环境恢复后又曾诱发被启动程序实机崩溃（详见 [从 i3wm AppImage 启动别的程序](../Docs/known-risks/i3wm-appimage-child-launch.md)）。
- **无拦截层设计**：当前 `linuxdeploy` 方案不含 `anylinux.so` / `LD_PRELOAD`，包内 ELF 通过 RPATH 查找 `AppDir/usr/lib/`；根 `AppRun` 仅前置仅含 20 个 i3 套件命令的 `$HERE/usr/bin`、末尾追加 `$HERE/etc/xdg` 到 `XDG_CONFIG_DIRS`，不导出 `LD_LIBRARY_PATH`、不改写 `XDG_CACHE_HOME` 与 `XDG_DATA_DIRS`，并在 `exec` 前显式 `unset APPDIR APPIMAGE ARGV0 OWD`。
- 完整差异与专属处理记录见 [模板差异说明](./docs/template-deviations.md)。

## 运行与兼容说明

在当前目录或通过软链接入口执行：

```bash
./dist/i3.AppImage
```

- **缓存路径边界与 2026-12-03 字体缓存排错结论**：
  - 切换为 `linuxdeploy` 版 `i3.AppImage` 后，普通系统程序以及 `linuxdeploy` / `appimagetool` 打包的 AppImage 恢复使用系统默认 `~/.cache`；其他由 `quick-sharun` 打包的应用依然由各自自带的 `AppRun.lib` 主动将缓存放进 `~/.cache/AppImage-Cache`，不受影响。
  - 实机验证中曾出现外部 `Qt6` 桌面程序（独立截图工具、商业终端客户端）在切回 `~/.cache` 时同时在宿主 `libfontconfig.so.1`（`FcCharSetHasChar`）段错误闪退，已查明**并非 `linuxdeploy` 导致**，而是宿主机 `~/.cache/fontconfig/` 遗留了错版本的 `*.cache-9 -> *.cache-12` 损坏软链接（此前被旧版 `i3` 的 `AppImage-Cache` 覆盖掩盖）；执行 `mv ~/.cache/fontconfig ~/.cache/fontconfig.bak && fc-cache -f` 重建干净缓存后两款程序均已恢复正常。`linuxdeploy` 版 `i3.AppImage` 不触碰 `fontconfig` 缓存，后续更新打包或更换新电脑（不搬运旧坏缓存）均不会复现此问题。
- **`i3status` 版本与 ALSA 音量插件边界**：
  - Ubuntu 24.04 官方仓库版 `i3` / `i3status` 分别为 `4.23` 与 `2.14`（`gaps` 已于 `4.22` 合入，不支持 `i3 4.24+` 关键字及 `i3status 2.15` 新增的 `status_idle` 配置项）。
  - 为保证宿主机未安装系统级 `alsa-lib` Pulse 插件时状态栏音量模块仍正常工作，[build_i3wm.sh](./build_i3wm.sh) 引入 `libasound2-plugins` 与 ALSA 基础配置，仅通过 `usr/bin/i3status` 包装脚本向 `usr/libexec/i3status` 注入 `ALSA_PLUGIN_DIR` / `ALSA_CONFIG_DIR` / `ALSA_CONFIG_PATH` / `PULSE_SERVER`，不导出给 `i3` 及其他桌面子进程。
- **更新后生效方式**：替换本地 `i3.AppImage` 时，正在运行的旧 `i3` 会话执行 `i3-msg restart` 仍会复用旧挂载点下的二进制；需重启系统或退出当前 X11 会话并重新进入，才会切换到新包。
- **不将 `i3lock` / `slock` 合入 `i3.AppImage`（原因与认证边界）**：
  - **PAM 与权限模型冲突**：`i3lock` 依赖 Linux-PAM（读取宿主 `/etc/pam.d/`、加载系统 PAM 认证模块如 `/lib/x86_64-linux-gnu/security/pam_unix.so` 或 `/usr/lib/security/pam_unix.so`，并调用 setgid 的 `/usr/sbin/unix_chkpwd`）；历史已明确记录过将 `i3lock` 混入 `i3.AppImage` 会导致认证环境冲突（输入正确密码也无法解锁）。若将 Ubuntu 24.04 构建的 `libpam.so.0` 混入 `i3.AppImage`，仍存在与宿主机 PAM 模块 ABI 不匹配的风险，且 `i3` 每次更新都会波及锁屏可用性；`slock` 则依赖宿主 `setuid`/用户组权限模型。
  - **与 `i3lock-color` 扩展参数不兼容**：[build_i3wm.sh](./build_i3wm.sh) 使用的 Ubuntu 24.04 官方仓库仅提供基础版 `i3lock`，不支持 `i3lock-color` 扩展参数（如 `--blur`、`--clock`、`--indicator`、`--insidever-color` 等）。主包仅保留 `xss-lock`，锁屏程序仍由宿主安装或独立 `i3lock.AppImage` 单独维护。

## 版本元数据

构建时由 `Common/apt/extract_installed_package.sh` 读取 Ubuntu 24.04 实际安装的 `i3-wm` 版本，并由 `Common/linuxdeploy/package_appimage.sh` 写入 `dist/version.txt`。统一版本清单键使用 `i3`，对应 Release 资产 `i3.AppImage`。

## 变更记录

### 2026-12-03：正式切换为 Ubuntu 24.04 + `linuxdeploy` 路线

- 将原 `Temporary/i3wm/build_i3wm_linuxdeploy.sh` 与 `patches/i3.svg` 正式迁入本目录为 [build_i3wm.sh](./build_i3wm.sh) 与 [patches/i3.svg](./patches/i3.svg)，脱离 `quick-sharun` 路线并严禁改回。
- 更新 `.github/appimage-apps.json`（`kind: "special"`）与 `.github/workflows/build.yml`（`ubuntu-24.04` 独立 `build_i3wm` Job），Release 资产名 `i3.AppImage`、版本键 `i3` 及 20 个命令入口名保持不变。
- 补充 `libasound2-plugins`、随包 ALSA Pulse 配置与 `i3status` 独立包装脚本（按 `usr/libexec/i3status` 分离 ELF），解决宿主机无系统级 Pulse 插件时状态栏音量输出异常的问题。

### 2026-11-27：按标准模板重写原 Arch `quick-sharun` 脚本（历史版本）

- 曾按 `arch-native.sh` 重写原脚本并验证 `4.25.1` 本体可运行；随后排查确认 `Anylinux-sharun 3.2.2 -> 3.11.0` 的 `execl` 拦截变化会影响桌面子进程树，决定脱离 `quick-sharun` 路线。

### 2026-09-16：接入统一软件版本元数据

仅增加版本读取、`dist/version.txt` 与统一 `software_versions.json` 映射，不改变现有 i3 程序集合、配置映射或锁屏边界。

## 实机验证

### 2026-12-03：用户实机验证通过

用户已确认 i3wm `4.23` 实机验证通过。

| 实测项目 | 通过结果 |
| --- | --- |
| 重启并重新进入 `i3` 会话 | 正常启动与重启，无环境或缓存回归 |
| 底部状态栏 `i3status` 与音量显示 | 状态栏、音量及系统托盘均正常显示 |
| `i3` 会话下截图与启动外部应用（独立截图工具、商业终端客户端） | 重启后均正常启动、截图与运行，无闪退 |

- **历史基线记录（2026-11-27）**：原 Arch `quick-sharun` 版 `4.25.1` 曾确认自身启动、`i3 --version` 与窗口管理基础功能正常，但受 `Anylinux-sharun` 子进程环境变动影响已弃用。
