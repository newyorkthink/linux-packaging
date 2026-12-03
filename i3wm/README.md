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

- **缓存路径边界**：切换为 `linuxdeploy` 版 `i3.AppImage` 后，普通系统程序以及 `linuxdeploy` / `appimagetool` 打包的 AppImage 恢复使用系统默认 `~/.cache`；其他由 `quick-sharun` 打包的应用依然由各自自带的 `AppRun.lib` 主动将缓存放进 `~/.cache/AppImage-Cache`，不受影响。
- **Perl 辅助脚本**：`i3`、`i3bar`、`i3-msg`、`i3status`、`dmenu`、`xss-lock` 均为原生 C 程序；`i3-dmenu-desktop`、`i3-migrate-config-to-v4` 与 `i3-save-tree` 直接调用宿主 `/usr/bin/perl`（核查历史旧版 `quick-sharun` 产物也未包含完整 Perl 或 `.pm` 模块，仅靠宿主 Perl 运行）。若需使用 `i3-save-tree`，宿主机需具备 `AnyEvent::I3` 与 `JSON::XS`（Debian/Kali 下对应 `libanyevent-i3-perl` 与 `libjson-xs-perl`）。
- **版本与配置边界**：Ubuntu 24.04 仓库版 `i3` 为 `4.23`（`gaps` 已于 `4.22` 合入主线，仅不支持 `4.24`–`4.25` 新增关键字如 `popup_during_fullscreen`、`swap_modifier`）。
- **更新后生效方式**：替换本地 `i3.AppImage` 时，正在运行的旧 `i3` 会话执行 `i3-msg restart` 仍会复用旧挂载点下的二进制；需重启系统或退出当前 X11 会话并重新进入，才会切换到新包。
- **旧版备份状态**：原 `quick-sharun` 脚本暂按 [AGENTS.md](../AGENTS.md) 规则原样备份为 `build_i3wm_old.sh`（已排除在所有 GitHub Actions 外），待本版实机验证完全通过后再予删除并清理引用。

## 版本元数据

构建时由 `Common/apt/extract_installed_package.sh` 读取 Ubuntu 24.04 实际安装的 `i3-wm` 版本，并由 `Common/linuxdeploy/package_appimage.sh` 写入 `dist/version.txt`。统一版本清单键使用 `i3`，对应 Release 资产 `i3.AppImage`。

## 变更记录

### 2026-12-03：正式切换为 Ubuntu 24.04 + `linuxdeploy` 路线

- 将原 `Temporary/i3wm/build_i3wm_linuxdeploy.sh` 与 `patches/i3.svg` 正式迁入本目录为 [build_i3wm.sh](./build_i3wm.sh) 与 [patches/i3.svg](./patches/i3.svg)，原 `quick-sharun` 脚本暂存为 `build_i3wm_old.sh`。
- 更新 `.github/appimage-apps.json`（`kind: "special"`）与 `.github/workflows/build.yml`（`ubuntu-24.04` 独立 `build_i3wm` Job），Release 资产名 `i3.AppImage`、版本键 `i3` 及 20 个命令入口名保持不变。
- 本版构建与实机运行待 GitHub Actions 产出后按下方核对清单完成实机复测。

### 2026-11-27：按标准模板重写原 Arch `quick-sharun` 脚本（历史版本）

- 曾按 `arch-native.sh` 重写原脚本并验证 `4.25.1` 本体可运行；随后排查确认 `Anylinux-sharun 3.2.2 -> 3.11.0` 的 `execl` 拦截变化会影响桌面子进程树，决定脱离 `quick-sharun` 路线。

### 2026-09-16：接入统一软件版本元数据

仅增加版本读取、`dist/version.txt` 与统一 `software_versions.json` 映射，不改变现有 i3 程序集合、配置映射或锁屏边界。

## 实机验证

- **当前状态（2026-12-03 切换版）**：代码与工作流已切换至 Ubuntu 24.04 + `linuxdeploy`（`4.23`），**待 GitHub Actions 构建完成后实机复测**（重点确认 `i3 --version`、`i3bar`、`i3status`、`i3-msg`、`dmenu`、`xss-lock`、`i3_restart` 及从 `i3` 启动外部图形程序、终端客户端与嵌套 AppImage 的缓存及运行表现）。
- **历史基线记录（2026-11-27）**：原 Arch `quick-sharun` 版 `4.25.1` 曾确认自身启动、`i3 --version` 与窗口管理基础功能正常，但受 `Anylinux-sharun` 子进程环境变动影响已弃用。
