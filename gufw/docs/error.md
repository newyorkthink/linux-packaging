# Gufw 构建故障记录

## 2026-11-17 主 desktop 自动选择错误

### 故障现象与发生阶段

首次构建在第二次 linuxdeploy 完成依赖部署、准备 AppDir 根目录桌面资源并运行 AppImage 输出插件时失败。后续最终封装和 Release 发布步骤未执行。

失败构建对应提交 [44f3a5e](https://github.com/newyorkthink/linux-packaging/commit/44f3a5eb576cc36a6b77d0d31f3bf7125dcaeefe)，原始日志见 [Build Gufw Job](https://github.com/newyorkthink/linux-packaging/actions/runs/43902110165/job/133421328107)。

### 报错原文

```text
WARNING: No desktop file specified, using first desktop file found: AppDir/usr/share/applications/python3.14.desktop
错误：Icon 名无法放到 AppDir 根目录：/usr/share/pixmaps/python3.14
ERROR: Failed to run plugin: appimage (exit code: 1)
```

### 触发条件与已核实原因

AppDir 同时包含 Gufw 和 Python 运行包提供的 desktop。`build_gufw.sh` 的第二次 linuxdeploy 调用没有传入 `--desktop-file`，工具自动选中了 `python3.14.desktop`。该文件的绝对图标路径随后被现有公共图标检查拒绝。

故障归属于应用构建脚本的主 desktop 选择。Gufw 上游提供的 desktop 使用 `Exec=gufw` 和 `Icon=gufw`，原文见 [gufw.desktop.in](https://github.com/costales/gufw/blob/26.04/gufw.desktop.in)。

### 修复内容

修改 `gufw/build_gufw.sh`，在第二次 linuxdeploy 调用中显式传入 `--desktop-file "$APPDIR/usr/share/applications/gufw.desktop"`，由 Gufw 自身的 desktop 部署根目录入口及图标。

### 处理状态与验证结果

已完成失败日志、上游 desktop、参数路径和调用顺序的静态核对。后续正式产物已发布，用户实测图形授权及主窗口启动通过；保留本次构建故障与修复过程。

用户实机验证通过，结果见 [README 实机验证](../README.md#实机验证)。

## 2026-12-02 动态 Python 运行包未同步至当前 APT 索引版本

### 故障现象与发生阶段

构建在“下载并准备应用”阶段调用 `Common/apt/extract_installed_package.sh` 下载并解包原生运行库时失败退出，退出码为 `100`。后续 Gufw DEB 下载、第二次 linuxdeploy 封装与 Release 发布均未执行。

失败构建对应提交 [3b542b9](https://github.com/newyorkthink/linux-packaging/commit/3b542b9b4288e3bdeb518fa1dd5379ebb1e9b98a)，原始日志见 [Build Gufw Job](https://github.com/newyorkthink/linux-packaging/actions/runs/46783168147/job/143145602253)。

### 报错原文

```text
E: Can't find a source to download version '3.12.3-1ubuntu0.17' of 'libpython3.12-minimal:amd64'
E: Can't find a source to download version '3.12.3-1ubuntu0.17' of 'libpython3.12-stdlib:amd64'
E: Can't find a source to download version '3.12.3-1ubuntu0.17' of 'python3.12:amd64'
E: Can't find a source to download version '3.12.3-1ubuntu0.17' of 'python3.12-minimal:amd64'
Error: Process completed with exit code 100.
```

紧贴上述报错之前输出的 `Desktop file not found, aborting` 与 `ERROR: Failed to run plugin: appimage (exit code: 1)` 来自前一阶段 `Common/linuxdeploy/initialize_appdir.sh` 的空 AppDir 初始化，属于预期输出并已在公共脚本内忽略，不是本次构建失败的原因。

### 触发条件与已核实原因

本次运行使用的 `ubuntu-24.04` 构建镜像（`20261122.23.1`）预装了 `3.12.3-1ubuntu0.17` 版本的 `python3.12`、`python3.12-minimal`、`libpython3.12-minimal` 和 `libpython3.12-stdlib`。Ubuntu 随后在 `noble-updates`／`noble-security` 发布 `3.12.3-1ubuntu0.18` 安全更新（USN-9293-1），刷新后的 APT 索引不再包含旧版本 `3.12.3-1ubuntu0.17`。

`build_gufw.sh` 在准备构建环境阶段仅向 `Common/apt/install_packages.sh` 传入元包 `python3` 与 `python3-minimal`（版本号 `3.12.3-0ubuntu2.1` 未变），未触发上述 4 个具体 `python3.12` 运行包升级。随后脚本动态拼出 `RUNTIME_PACKAGES` 并直接交给 `Common/apt/extract_installed_package.sh`；该公共入口按设计不重装软件，读取已安装版本 `3.12.3-1ubuntu0.17` 后执行精确版本 `apt-get download`，因此找不到下载源并退出。

故障归属于 `gufw/build_gufw.sh` 未在调用 `extract_installed_package.sh` 前将动态识别的运行包同步到当前 APT 索引版本。

### 修复内容

修改 `gufw/build_gufw.sh`，在动态生成 `RUNTIME_PACKAGES` 后、检查已安装状态和调用 `Common/apt/extract_installed_package.sh` 之前，增加一行 `Common/apt/install_packages.sh --no-update "${RUNTIME_PACKAGES[@]}"`，沿用本次已刷新的 APT 索引将全部动态运行包同步到当前仓库版本，不写死 Python 次版本号。

### 处理状态与验证结果

已完成失败日志、调用链、APT 索引与精确版本解包逻辑的核对。提交 [9d767c4](https://github.com/newyorkthink/linux-packaging/commit/9d767c487c9b743e0d8651f3293a0c3905d1e971) 触发的 [Build Gufw Job](https://github.com/newyorkthink/linux-packaging/actions/runs/46792497988/job/143158233904) 构建与发布通过，用户实机启动 Gufw 26.04.0 主窗口、中文界面、深色主题、图标、规则列表与关于窗口均显示正常。
