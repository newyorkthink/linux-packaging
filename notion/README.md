# Notion AppImage

本目录将 Notion 官方 Linux Flatpak 仓库（[app.linux-packages.notion.com](https://app.linux-packages.notion.com/)）中的 `com.notion.app.desktop.notion`（`stable` 分支）重新封装为 `notion.AppImage`，沿用仓库统一的 Arch Linux AnyLinux / `quick-sharun` 路线（与 `bluemail` 相同结构）。现有 Electron DEB 与系统安装模板不覆盖 OSTree 验签检出和 ASAR 版本读取，因此采用专用打包流程，不新增标准模板。

## 用途与产物

- 官方原生 Linux x86_64 Electron 桌面客户端，不经过 Windows 移植或第三方套壳。
- 最终发布资产为 `dist/notion.AppImage`，成功生成后写入 `dist/version.txt`。
- 构建入口为 `notion/build_notion.sh`，由 `.github/workflows/build.yml` 标准 Arch matrix 调度；清单 key 为 `notion`。

## 打包方式

1. 调用公共入口 [`Common/download/download_flatpak_ostree.sh`](../Common/README.md#官方-flatpak-ostree-仓库检出)，下载 `https://app.linux-packages.notion.com/notion.flatpakrepo`、提取官方 GPG 公钥并在隔离 OSTree 仓库中强制 `gpg-verify=true` 验签拉取、检出 `app/com.notion.app.desktop.notion/x86_64/stable`（无需安装 Flathub runtime 或 Flatpak 守护进程）。
2. 从检出的 `resources/app.asar` 内 `package.json` 动态读取真实版本号（如 `7.46.0`）写入 `work/source-version.txt`。
3. 将 `files/lib/com.notion.app.desktop.notion/` 复制到 `AppDir/shared/bin/`，移除 `chrome-sandbox`；提取官方 `.desktop` 与 `512x512` PNG 图标并适配为 `Exec=Notion %U`、`Icon=notion`、`StartupWMClass=Notion`。
4. 调用 `quick-sharun` 收集 `Notion`、`audio_proxy`、`chrome_crashpad_handler`、`resources/notion-meeting-notes-host`，并显式纳入原生 `.node` 模块及桌面集成所需的 `libnotify.so.4`、`libsecret-1.so.0`、`libayatana-appindicator3.so.1`、`libpipewire-0.3.so.0`、`libxkbcommon-x11.so.0`。
5. 按标准生成包内 `zh_CN.UTF-8` locale，写入 `90-notion-arguments.hook`（`--no-sandbox`）与 `20-notion-protocol.hook`（注册 `notion://`、`notion-agents://`），建立相邻资源软链后封装 `dist/notion.AppImage`。

## 维护说明

- [模板差异说明](docs/template-deviations.md)：分类归属、公共固定注释与所有专属/兼容处理说明。
- [打包分类](../Docs/packaging-classification.md#直接下载安装包)：与 `BlueMail` 同归入「用 quick-sharun 打包的 Electron 程序 — 直接下载安装包」一处。

## 运行

```bash
chmod +x notion.AppImage
./notion.AppImage
```

## 实机验证

### 2026-12-08：用户实机验证通过

用户已确认 Notion `7.46.0` AppImage 实机验证通过。

| 实测项目 | 通过结果 |
| --- | --- |
| 启动与登录回调 | AppImage 正常启动，使用宿主 Chromium 完成 `notion://` 协议回调并进入工作区，`SqliteServer` 运行正常。 |
| 中文界面与输入法 | 主界面与菜单均为简体中文；Fcitx5 中文候选框正常弹出，中文文本可正常输入上屏。 |
| 关于窗口与版本 | 关于对话框正常显示官方图标与版本号 `7.46.0 (172947a)`。 |
| 系统文件对话框 | GTK 文件保存对话框正常打开，目录与中文文件名显示正常。 |

## 变更记录

### 2026-12-08：新增公共 Flatpak OSTree 检出入口与 Notion AppImage 构建

- 依据：核查官方 `https://app.linux-packages.notion.com/`（当前版本 `7.46.0`，Electron `45.3.1`），通过 `ostree` 验签检出 `com.notion.app.desktop.notion`，确认主程序 `Notion`、辅助程序 `audio_proxy` / `notion-meeting-notes-host` 及原生 `.node` 模块（`better-sqlite3`、`node-pipewire`、`progress_bar.node`）均为原生 Linux x86_64 ELF。
- 修改文件：`Common/download/download_flatpak_ostree.sh`、`Common/README.md`、`notion/build_notion.sh`、`notion/README.md`、`.github/appimage-apps.json`、`.github/workflows/build.yml`、`Docs/packaging-classification.md`。
- 验证状态：已完成 Actions 正式构建并通过 Linux 实机验证（启动、`notion://` 登录回调、中文界面、Fcitx5 中文输入、关于窗口 `7.46.0 (172947a)` 与 GTK 文件保存对话框均正常），见[实机验证](#实机验证)。
