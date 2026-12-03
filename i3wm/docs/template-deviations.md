# i3wm 模板差异说明

## 标准底稿与来源核实

- **标准模板**：[linuxdeploy-cli-apt.sh](../../Templates/appimage/linuxdeploy-cli-apt.sh)
- **构建脚本**：[build_i3wm.sh](../build_i3wm.sh)
- **来源说明**：Ubuntu 24.04 LTS 官方仓库包 `i3-wm`（当前版本 `4.23`），配套命令来自官方 `i3status`、`suckless-tools`、`xss-lock`。由于上游 `pkgforge-dev/Anylinux-sharun` 运行时更新会直接改变 `i3` 通过 `execl` 派生的全部桌面子进程环境并带来 `AppImage-Cache` 泄漏与崩溃风险，`i3wm` 已脱离 `quick-sharun` 路线并严禁改回。

## 依赖安装核对

对照模板单行包安装接口，在 [build_i3wm.sh](../build_i3wm.sh#L19) 显式安装以下 6 个 Ubuntu APT 包：

- `i3-wm`、`i3status`、`suckless-tools`、`xss-lock`、`librsvg2-bin`（供 `Common/appimage/prepare_appdir_for_appimagetool.sh` 将官方 SVG 图标转为 256×256 PNG 供 `appimagetool` 封装）、`libasound2-plugins`（为 `i3status` 音量模块提供 PulseAudio / PipeWire ALSA 控制插件）。

## 当前启用的模板差异与专属处理

| 差异项 | 所在位置 | 原因与影响 |
| --- | --- | --- |
| 伴随包按白名单提取 6 个命令 | [build_i3wm.sh](../build_i3wm.sh#L38-L62) | 将 `i3status`、`suckless-tools`、`xss-lock` 解包到独立暂存目录 `companion-stage`，仅复制 `i3status`、`dmenu`、`dmenu_path`、`dmenu_run`、`stest`、`xss-lock` 与 `/etc/i3status.conf`，严格排除 `slock`、`i3lock` 等锁屏与无关命令。 |
| `i3-with-shmlog` 相对软链接与 20 工具断言 | [build_i3wm.sh](../build_i3wm.sh#L64-L79) | 将 `i3-with-shmlog` 统一为相对软链接 `i3`，构建期校验 20 个预期入口齐全且不含 `slock` / `i3lock`。 |
| 默认配置同步至 `AppDir/etc/xdg/` | [build_i3wm.sh](../build_i3wm.sh#L81-L84) | 复制 `/etc/i3` 与 `/etc/i3status.conf` 到 `AppDir/etc/xdg/` 并在 `AppRun` 末尾追加 `$HERE/etc/xdg` 到 `XDG_CONFIG_DIRS`，无需用户配置或 `PATH_MAPPING` 即可回退默认配置。 |
| `i3status` 随包 ALSA Pulse 插件与配置注入 | [build_i3wm.sh](../build_i3wm.sh#L86-L135) | 从 `libasound2-plugins` 仅复制 3 个 Pulse 插件 `.so`、`/usr/share/alsa` 与 PulseAudio conf 到包内，并在包内 `alsa.conf` 注入 `ALSA_CONFIG_DIR` 钩子；随后在核心打包时额外 `--deploy-deps-only` 部署其 `libpulse` 等依赖。 |
| 官方 SVG 图标与 `.desktop` 字段修补 | [build_i3wm.sh](../build_i3wm.sh#L137-L160) | 使用取自官方 `i3/i3` 的 [patches/i3.svg](../patches/i3.svg) 避开旧版 `30×29` 非正方形 `logo-30.png`；移除 `i3-with-shmlog.desktop`，并在 `i3.desktop` 统一 `Icon=i3`、`Categories=System;`、`StartupWMClass=i3`。 |
| `AppRun` 多工具分派与外层环境清理 | [build_i3wm.sh](../build_i3wm.sh#L174-L201) | 先解析 `ARGV0`/`APPIMAGE`/`$0`（或首参数）确定目标工具，再 `unset APPDIR APPIMAGE ARGV0 OWD`；仅前置含 20 个命令的 `$HERE/usr/bin`、末尾追加 `XDG_CONFIG_DIRS`，**不导出 `LD_LIBRARY_PATH`**，不修改 `XDG_CACHE_HOME` 与 `XDG_DATA_DIRS`。 |
| 构建期附加 PulseAudio 私有库目录 | [build_i3wm.sh](../build_i3wm.sh#L209-L210) | 构建期临时附加 `/usr/lib/x86_64-linux-gnu/pulseaudio` 供 `linuxdeploy` 解析 `i3status` 与插件依赖的 `libpulsecommon`，不写入运行时 `AppRun`。 |
| `i3status` 私有 ALSA 包装与插件 RPATH | [build_i3wm.sh](../build_i3wm.sh#L217-L236) | 使用 `patchelf` 为 `usr/lib/alsa-lib/*.so` 设置 `$ORIGIN/..`；将真实 `i3status` ELF 移至 `usr/libexec/i3status`（保持 `$ORIGIN/../lib` 有效），仅在 `usr/bin/i3status` 包装脚本设置 `ALSA_PLUGIN_DIR`、`ALSA_CONFIG_DIR`、`ALSA_CONFIG_PATH`、`PULSE_SERVER`，确保不泄露到桌面其他子进程。 |

## 打包边界（延续既定基线）

- **不打包 Perl 及 `linuxdeploy-plugin-perl`**：核查历史旧版 `i3.AppImage` 产物也未包含 `perl` 可执行文件及 `.pm` 模块，`i3-dmenu-desktop`、`i3-migrate-config-to-v4` 与 `i3-save-tree` 均调用宿主 `/usr/bin/perl`；且 `i3` 的 `AppRun` 需将 `$HERE/usr/bin` 置于桌面子进程 `PATH` 最前，若打入第三方可重定位 Perl 会劫持整个终端与系统脚本中的 `perl` 命令，同时插件内置的无校验下载也违反仓库公共下载规范。
- **不打包 `i3lock` 与 `slock`**：与主 AppImage 的认证及权限模型冲突（历史已记录将 `i3lock` 打入 `i3.AppImage` 会触发 PAM 认证异常导致输入正确密码也无法解锁；若将 Ubuntu 24.04 的 `libpam.so.0` 混入 `i3.AppImage` 仍存在跨环境 PAM 模块 ABI 风险，且 Ubuntu 官方仓库仅提供基础版 `i3lock`、不支持 `i3lock-color` 扩展参数，`slock` 依赖宿主权限/用户组），主包仅保留 `xss-lock` 调用宿主或独立锁屏程序。

## 实机验证

验证计划与实机复测状态见 [i3wm README](../README.md#实机验证)。
