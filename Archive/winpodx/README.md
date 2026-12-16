# WinPodX AppImage

**已归档（2026-12-16）**　WinPodX 使用频率低，配置较复杂，已停止构建和发布。本地 Windows 虚拟机改用 [Virt Manager](../../virt-manager/README.md) 管理。以下保留归档前的打包方式、修复记录和实测结果。如需恢复，按[重新启用步骤](../README.md#重新启用)处理。

## 用途与产物

本仓库对 `kernalix7/winpodx` 最新正式版的 x86_64 AppImage 应用兼容补丁，再封装为 `winpodx.AppImage`。产物沿用上游内置的 FreeRDP 3 二进制和核心库。

## 技术栈与打包方式

WinPodX 使用 Python 和 PySide6，并内置 FreeRDP 3。现有 `appimagetool-direct.sh` 模板直接封装已准备的 AppDir。WinPodX 还要解包官方 AppImage，保留音频回退、Qt 私有 XCB 库隔离和托盘入口修复，因此采用[专用打包流程](../../Docs/packaging-classification.md#专用打包流程)。

构建脚本通过公共入口下载并校验官方 AppImage，解包后将 XCB 运行库装入 PySide6 的私有目录。随后应用音频与 `AppRun` 补丁，补齐可重定位的托盘入口、图标和桌面文件，再用公共封装入口生成 AppImage。补丁与上游源码的对应关系见[模板差异](./docs/template-deviations.md)。

## 版本元数据

公共下载入口返回本次使用的上游正式版本号。封装成功后，`Common/linuxdeploy/package_appimage.sh` 输出产物的 SHA-256，并将版本号原子写入 `dist/version.txt`。GitHub Actions 上传 `software-version-winpodx`，再用发布资产的 SHA-256 更新 `software_versions.json` 中的 `winpodx` 条目。

## 构建与运行

[归档前的构建任务](https://github.com/newyorkthink/linux-packaging/blob/21276e174302ec533f39ae09654b46e88c849392/.github/workflows/build.yml#L1597-L1640)直接调用[构建脚本](./build_winpodx.sh)。音频与 `AppRun` 补丁由[补丁脚本](./patches/patch_appdir.py)写入解包后的 AppDir。

在 Linux 终端进入 AppImage 所在目录后执行。

```bash
# 启动 WinPodX。
./winpodx.AppImage
```

## 变更记录

### 2026-11-29：接入公共打包入口并移除旧 CI 冒烟脚本

- 将 WinPodX 登记为专用打包项目，下载、解包、私有 XCB 库提取、封装工具准备和产物生成均改用公共入口。
- 将原有音频与 `AppRun` 补丁提取到 `patches/patch_appdir.py`，删除 Qt 辅助脚本和旧 CI 冒烟脚本。
- 构建 Job 直接执行正式脚本，封装完成后生成 `dist/version.txt`。

### 2026-10-30：补齐 appimagetool 要求的权限

- [Actions run 41010671616](https://github.com/newyorkthink/linux-packaging/actions/runs/41010671616) 中，appimagetool continuous build 333（git `b082d2e`，2026-10-29）报 639 处权限错误。上游 terminfo 目录权限为 `0700`，构建未生成 AppImage。
- 当时在封装前加入 `Common/appimage/prepare_appdir_for_appimagetool.sh`，保留原命令 `ARCH=x86_64 appimagetool "$APPDIR" "$OUTFILE"` 和 `AppRun`。当次对公共脚本做了语法与临时目录检查。现在由 `Common/linuxdeploy/package_appimage.sh` 调用同一权限准备入口。

### 2026-10-11：跟上官方 v0.12.0 的 FreeRDP 文件名

- 官方 AppImage 改用 `xfreerdp3` 和 `wlfreerdp3`，并移除 `xfreerdp` 与 `sdl-freerdp`。
- 构建继续使用可运行的 `winpodx-x86_64.AppImage`。约 945 MB 的 `winpodx-appimage-sources.tar.gz` 不在镜像范围。
- 沿用官方 FreeRDP、Pulse/ALSA 音频回退和 Qt/XCB 隔离。

### 2026-09-16：接入统一软件版本元数据

工作流从当时的 `winpodx-release-version.txt` 读取 `version=` 字段，并生成标准的 `dist/version.txt`。该次修改沿用原有音频、Qt/XCB、FreeRDP、图标补丁和 Release 资产名。

## 实机验证

### 2026-11-29：用户实机验证通过

用户已确认 WinPodX `0.12.1` 实机验证通过。

| 实测项目 | 通过结果 |
| --- | --- |
| CLI 启停与日志 | `winpodx app run desktop`、`winpodx gui --foreground` 与 `winpodx pod stop` 均正常执行，并输出日志路径及停止提示。 |
| GUI 仪表板与健康检查 | 中文仪表板正常显示活动状态、`Desktop` 进程与最近应用；`信息` 页健康检查总状态 `OK`（`pod_running`、`rdp_port` `127.0.0.1:3390`、`agent_health` `0.2.2-rev4`、`agent_auth_ready`、`guest_exec`、`guest_summary` Windows 11 专业版 `build=26200`、`oem_version`、`password_age` 均 `OK`）。 |
| RDP 桌面、输入法与剪贴板 | 通过内置 FreeRDP 3（`xfreerdp`）正常打开完整 Windows 11 桌面，Microsoft Word 中宿主中文输入法与剪贴板文字/截图粘贴均正常，系统托盘显示 WinPodX 图标。 |

#### 运行观察

- `信息` 页中的 `guest_mount` 在 `reverse-open disabled` 配置下显示 `SKIP`，属当前未启用反向打开时的预期状态，不影响桌面与办公应用使用。
