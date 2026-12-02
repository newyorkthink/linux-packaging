# FileZilla AppImage

## 用途与产物

本目录在 Ubuntu 24.04 原生构建环境中通过 `linuxdeploy`（GTK3 插件）和官方 `appimagetool`（Type 2 runtime）封装 FileZilla，产物为 `dist/filezilla.AppImage`。

## 打包方式

- 以 [GTK Ubuntu 仓库模板](../Templates/appimage/linuxdeploy-gtk-apt.sh) 为底稿，通过 `Common/apt/install_packages.sh` 安装 `filezilla`、`filezilla-common` 及 GTK3 / 输入法构建依赖。
- 通过 `Common/apt/extract_installed_package.sh` 按已安装版本下载并解包 `filezilla` 与 `filezilla-common`，随包保留主程序、`fzsftp`、`fzputtygen`、私有运行库、界面资源与 `zh_CN` 翻译。
- 通过 `Common/apt/download_and_extract_packages.sh` 解包 Adwaita 图标与 GTK 主题资源，并通过 `Common/linuxdeploy/prepare_locale.sh` 生成包内 `zh_CN.UTF-8` locale。
- 第二次 `linuxdeploy` 启用 GTK3 插件，同时用 `--deploy-deps-only` 收集 `fzsftp` 与 `fzputtygen` 的共享库依赖；最终由 `Common/linuxdeploy/package_appimage.sh` 封装并写入 `dist/version.txt`。
- 已检索 `pkgforge-dev` 组织，未找到对应 FileZilla 正式打包仓库，仅存在上游请求 Issue，因此按本仓库 Ubuntu 24.04 `linuxdeploy` 规范直接维护。

相关说明：

- [模板差异](./docs/template-deviations.md)
- [固定配置](./docs/hardcoded.md)
- [打包分类](../Docs/packaging-classification.md#linuxdeploy)

## 运行

下载 Release 中的 `filezilla.AppImage` 后赋予执行权限并直接运行：

```bash
chmod +x ./filezilla.AppImage
./filezilla.AppImage
```

## 常见问题与排错

### 从更高版本迁移后提示 `queue.sqlite3` 加载失败

- **报错类型**：用户配置目录中遗留的高版本传输队列数据库与当前包版本之间存在 SQLite schema 降级不兼容（非 AppImage 缺少 `libsqlite3.so.0` 或打包运行库缺失）。
- **报错原文**：

```text
An error occurred loading the transfer queue from "~/.config/filezilla/queue.sqlite3".
Some queue items might not have been restored.
```

- **触发原因**：如果宿主机之前运行过更新版本的 FileZilla（例如 `3.72.1`，会把 `~/.config/filezilla/queue.sqlite3` 的 SQLite `user_version` 升级到 `9`），再改用当前 Ubuntu 24.04 仓库版的 `3.66.5`（最高支持 `PRAGMA user_version = 8`）时，程序会保护性拒绝加载高版本队列数据库并弹出上述提示。已保存站点（`sitemanager.xml`）、全局设置（`filezilla.xml`）和证书不会受影响。
- **处理方法**（仅清理传输队列库文件，不影响站点记录与设置；若存在未传完且仍需保留的队列任务，请先记录或处理后再删除）：

```bash
# 查看旧队列数据库中是否还有未传完的文件记录和站点队列记录（files=0 表示无待传任务）
sqlite3 -readonly "$HOME/.config/filezilla/queue.sqlite3" "SELECT count(*) FROM files;"

# 若 ~/.config/filezilla/queue.sqlite3 是软链接，先查看其真实指向路径
readlink -f "$HOME/.config/filezilla/queue.sqlite3"

# 确认无需保留队列项后删除旧版队列库（若上面为软链接，可改删 readlink 查出的目标文件，保留原软链接位置），随后重开 filezilla.AppImage 自动新建 v8 库
rm -f "$HOME/.config/filezilla/queue.sqlite3"
```

## 版本元数据

`Common/apt/extract_installed_package.sh` 读取 Ubuntu 24.04 实际安装的 `filezilla` 版本并去掉 epoch 与 Debian 修订号作为上游版本；`Common/linuxdeploy/package_appimage.sh` 在封装成功后写入 `dist/version.txt`，由 `.github/workflows/build.yml` 的 `Build FileZilla` Job 发布资产并更新 `latest` Release 的 `software_versions.json`。

## 实机验证

### 2026-12-02：用户实机验证通过

用户已确认 FileZilla `3.66.5` 实机验证通过。

| 实测项目 | 通过结果 |
| --- | --- |
| 启动与深色主题 | 启动无旧队列库弹窗，应用显示 Adwaita 深色界面；关于信息确认版本为 3.66.5 |
| 中文界面与输入法 | 菜单、标签、本地与远程视图及队列栏显示简体中文，Fcitx5 候选框可正常上屏 |
| 站点管理与 SFTP 连接 | 站点管理器配置可用，已通过 fzsftp 与 SSH Agent 公钥连接远程并列出目录 |

#### 运行观察

- 终端日志输出 Fontconfig 初始化提示，以及开启调试菜单且打开站点管理器端口框时的 GtkSpinButton 尺寸警告与 wxTextCtrl 焦点调试信息，界面操作与连接均正常。

## 核对与状态

- 2026-12-02：首次新增 `filezilla` 的 Ubuntu 24.04 `linuxdeploy` 构建脚本、文档与工作流接入；GitHub Actions `Build FileZilla`（`46799476703`）构建并发布 `filezilla.AppImage`（v`3.66.5`）成功。
- 2026-12-02：实机启动 `filezilla.AppImage` 出现浅色界面、英文界面及旧版配置 `queue.sqlite3` 弹窗。核查解包目录与宿主环境确认：`linuxdeploy-plugin-gtk.sh` 在无暗色外观配置下强制写入 `GTK_THEME=Adwaita:light`；宿主 `LC_ALL`（如 `en_US.utf8`）会覆盖 `LANG=zh_CN.UTF-8`；`LD_LIBRARY_PATH` 中的 `$HERE/usr/lib/x86_64-linux-gnu:` 属冗余项（`RUNPATH` 为 `$ORIGIN/../lib` 且库文件已迁入 `usr/lib`）。已在 `build_filezilla.sh` 去掉该冗余路径、固定 `GTK_THEME=Adwaita:dark`，并通过 `exec env LC_ALL=zh_CN.UTF-8 ...` 启动主程序；`queue.sqlite3` 弹窗实证为旧配置（`3.72.1` / `user_version = 9`）降级给 `3.66.5`（支持 v8）所致，已将排查方法记入本 README。
