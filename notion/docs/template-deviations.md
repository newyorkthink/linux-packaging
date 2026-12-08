# Notion 模板差异说明

本文记录 `notion/build_notion.sh` 相对仓库 quick-sharun Electron 模板（参考同类 `BlueMail` 的 `AppDir/shared/bin` 封装结构）的专属差异、注释归属与采用原因。公共固定注释遵循 [quick-sharun 固定注释标准](../../Docs/quick-sharun-comments.md)。

## 分类归属

Notion 为官方原生 Linux Electron 应用，通过公共入口 `Common/download/download_flatpak_ostree.sh` 独立验签拉取官方 Flatpak OSTree 仓库并解包封装，与 `BlueMail`（官方 Snap 解包至 `AppDir/shared/bin`）同属 [用 quick-sharun 打包的 Electron 程序 — 直接下载安装包](../../Docs/packaging-classification.md#直接下载安装包)，仅登记于该表一处。

## 专属处理与兼容处理清单

| 位置 | 标注类型 | 具体处理与依据 |
| --- | --- | --- |
| 依赖安装 | `# 本程序专属处理：` | 除公共 `--base` 外，安装 `ostree`、Electron GTK3/NSS/PipeWire 运行依赖及 `fcitx5-gtk`；不安装 Flatpak 守护进程或 Flathub runtime。 |
| `APP_ROOT` 与 `NOTION_FILES` / `NOTION_APP_DIR` | `# 本程序专属处理：` | 显式定位 Flatpak 检出目录 `work/checkout/files/lib/com.notion.app.desktop.notion` 及封装目标 `AppDir/shared/bin`，便于后续软链保留 Electron 相对资源路径。 |
| 官方源拉取 | `# 本程序专属处理：` | 单行调用公共入口 `Common/download/download_flatpak_ostree.sh`，使用官方 `GPGKey` 开启 `gpg-verify=true` 验签检出 `com.notion.app.desktop.notion`。 |
| 版本读取 | `# 本程序专属处理：` | 直接解析官方 `resources/app.asar` 内 `package.json` 的 `version` 字段写入 `work/source-version.txt`，再交由公共 `read_app_version.sh` 读取并 `export VERSION`。 |
| 程序目录与桌面资源 | `# 本程序专属处理：` | 复制官方程序目录并移除 `chrome-sandbox`；提取官方 `.desktop` 与 `512x512` PNG 图标，将 `Exec=`、`Icon=` 和 `StartupWMClass=` 适配为 AppImage 入口。 |
| `NO_STRIP=1` 与 `STRACE_MODE=0` | `# 本程序专属处理：` | 参照 `bluemail`，保留 Electron 二进制符号并关闭运行跟踪扫描。 |
| `quick-sharun` 额外输入 | `# 本程序专属处理：` | 显式收集 `audio_proxy`、`chrome_crashpad_handler`、`resources/notion-meeting-notes-host`，以及原生 `.node` 模块（`node-pipewire`、`progress_bar.node`）和托盘/通知/密钥链所需的动态库。 |
| `.env` 与 `90-notion-arguments.hook` | `# 本程序专属处理：` | 固定 `SHARUN_EXTRA_LIBRARY_PATH`、`SHARUN_WORKING_DIR` 并传入 `--no-sandbox`，随后在 `AppDir/bin` 建立相邻资源软链。 |
| `20-notion-protocol.hook` | `# 本仓库兼容处理：` | 复用 `Common/desktop/write_scheme_hook.sh` 在启动时注册 `notion://`、`notion-agents://` 及 Markdown MIME 关联。 |
