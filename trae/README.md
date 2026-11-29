# Trae AppImage

## 打包方式

Trae 是 Electron 桌面应用。本仓库以 [electron-deb.sh](../Templates/quick-sharun/electron-deb.sh) 的公共阶段为基线，按[直接下载安装包](../Docs/packaging-classification.md#直接下载安装包)的路线生成 `trae.AppImage`。

- [构建脚本](./build_trae.sh)先安装 AUR `trae` 和运行依赖，再用公共 tar 入口独立下载中国站官方 x64 归档。包通过 AUR 的 BLAKE2b-512 摘要校验后解包到 `work/unpacked`，完整的程序目录放入 `AppDir/bin/`。
- 产物版本来自同次下载的 AUR 元数据。脚本同时核对已安装包的版本，确保桌面文件和图标与归档版本一致。
- 封装时沿用 `ckg` 冲突库清理、构建期 `libsscronet.so` 依赖解析及桌面启动设置。详细处理见[模板差异](./docs/template-deviations.md)。

## 运行

在 Linux 终端进入 AppImage 所在的目录后执行。

```bash
# 启动 Trae。
./trae.AppImage
```

## 变更记录

### 2026-11-29：接入公共 AUR tar 打包流程

- 安装、工作区准备、下载校验、解包和版本读写改用公共入口。
- 清理应用脚本中重复安装的基础包和 Xorg 包，补充 Fcitx5 GTK 3 输入模块和包内中文 locale。
- 保留 `ckg` 冲突库清理，以及对 `libsscronet.so`、ZeroMQ、NSS 和输入法模块的处理。构建时在工作区准备 AppImage 的桌面启动项及版本字段。

## 实机验证

### 2026-11-29：用户实机验证通过

用户已确认 Trae `2.3.106769` 实机验证通过。

| 实测项目 | 通过结果 |
| --- | --- |
| 启动与中文界面 | 从终端正常启动，中文主界面与资源管理器加载完整。 |
| 中文输入 | 设置页搜索栏内 Fcitx5 中文输入与候选框正常。 |
| 浏览器登录回传 | 点击登录后正常拉起系统浏览器完成 `trae.ai/authorization` 登录授权，桌面端同步更新为已登录账号状态。 |
| AI 对话与退出 | 右侧 TRAE 对话面板发送消息可正常收到回复；关闭窗口后主进程与扩展宿主进程正常退出。 |

#### 运行观察

- 启动日志中出现的 Fontconfig 缓存版本提示与退出时 `vscode:previewSessionEnded` / `previewSessionSelected` 未注册处理器提示均不影响使用与正常退出。
