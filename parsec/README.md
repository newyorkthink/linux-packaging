# Parsec AppImage

用于将 Parsec 官方 Linux x86_64 客户端重新封装为 AppImage，重点保留官方启动资源、FFmpeg 4.4 解码 ABI、libjpeg v8 ABI、通用 VA-API loader、图形 / 音频运行时以及简体中文 UTF-8 locale。

## 用途与产物

- 打包对象：Parsec Linux 客户端。
- 最终产物：`parsec.AppImage`。
- Release 资产名：`parsec.AppImage`。
- 正式构建入口：`.github/workflows/build.yml` 中的标准矩阵构建流程（`build_standard`，`artifact_dir: parsec/dist`）。
- 上游程序来源：AUR `parsec-bin`；其 PKGBUILD 从 Parsec 官方 `parsec-linux.deb` 获取程序本体，构建时先通过 `Common/arch/install_packages.sh --aur-deb` 校验安装，再由 `Common/aur/download_deb_source.sh` 独立下载并解包同一官方 DEB。
- 当前仅构建 x86_64。
- Linux 端只作为 Parsec Client 使用；Parsec 官方当前不支持 Linux Hosting。

本目录只处理 AppImage 重打包、依赖收集和运行兼容，不修改 Parsec 的账号、授权、网络协议或付费功能。

## 技术栈

Parsec Linux 客户端是闭源原生 Linux 程序，官方入口为 `/usr/bin/parsecd`，并使用 `/usr/share/parsec/skel/` 中的 `appdata.json` 与 `parsecd-*.so` 启动资源。

根据 Parsec 当前 Linux 官方文档：

- Linux 客户端基于 X11，也可在 XWayland 下运行。
- Client Renderer 支持 OpenGL；Vulkan 作为实验选项，具体可用项取决于系统与硬件。
- Decoder 正常应能提供 Hardware、Software，部分硬件还会出现 NVIDIA 等厂商选项。
- Linux 运行依赖明确包括 `libavcodec.so.58` 与 `libavutil.so.56`。
- Parsec 官方当前明确支持 Ubuntu 22.04 LTS Desktop；其他发行版可能可用，但不属于其正式支持范围。

AUR `parsec-bin` 当前依赖 `ffmpeg4.4`，与官方要求的 FFmpeg 4.4 ABI 一致；同时把 `libva` 标记为硬件加速解码的可选依赖。Arch Linux 当前 `libjpeg-turbo` 提供真实的 `libjpeg.so.8`，不能用 `libjpeg.so.62` 的软链接冒充该 ABI。构建脚本因此显式收集 Parsec 官方动态模块、`libavcodec.so.58`、`libavutil.so.56`、`libswresample.so.3`、`libjpeg.so.8` 与通用 libva loader。Intel / NVIDIA / VDPAU 厂商 backend 不固定封装进 AppImage，继续由宿主实际 GPU 驱动栈决定。

## 打包方式

当前路线为 **Arch Linux + quick-sharun**（[build_parsec.sh](./build_parsec.sh)，不新增第 14 份模板，相关取舍与差异见 [模板差异](./docs/template-deviations.md)、[上游差异](./docs/pkgforge-differences.md) 与 [固定配置](./docs/hardcoded.md)）：

1. 通过 `Common/arch/install_packages.sh --base` 安装仓库规定的最小 Arch Linux AppImage 构建依赖。
2. 通过 `Common/arch/install_packages.sh --aur-deb "parsec-bin" "$(uname -m)" --wayback --source-filename 'parsec-bin-{version}.deb' -- dpkg ffmpeg4.4 libjpeg-turbo libva` 安装依赖与 AUR `parsec-bin`（保留 Wayback 回退与 `parsec-bin-{version}.deb` 文件名匹配）：
   - `ffmpeg4.4` 提供 Parsec 官方要求的 FFmpeg 4.4 解码 ABI。
   - `libjpeg-turbo` 提供真实的 `libjpeg.so.8` / libjpeg v8 ABI。
   - `libva` 提供通用 VA-API loader。
3. 通过 `Common/aur/download_deb_source.sh "parsec-bin" "$(uname -m)" work/app.deb --wayback --source-filename 'parsec-bin-{version}.deb'` 独立下载官方 DEB 并用 `Common/archive/extract_archive.sh` 解包至 `work/unpacked`，取出 `/usr/bin/parsecd` 并校验 `/usr/share/parsec/skel/appdata.json` 与 `parsecd-*.so` 存在。
4. 通过 `quick-sharun` 同时收集 `AppDir/bin/parsecd`、官方 `parsecd-*.so` 模块、FFmpeg 4.4 的关键解码库、`libjpeg.so.8` 与通用 VA-API loader；不固定封装 Intel / NVIDIA / VDPAU 厂商 backend。
5. 使用 `PATH_MAPPING='/usr/share/parsec:${SHARUN_DIR}/share/parsec'` 将运行时固定的 `/usr/share/parsec` 映射到 AppImage 内的官方资源目录，并从 `work/unpacked/usr/share/parsec/.` 完整保留 `appdata.json` 与官方动态模块至 `AppDir/share/parsec/`。
6. 启用 `quick-sharun` 的 `DEPLOY_OPENGL=1`、`DEPLOY_PIPEWIRE=1`、`DEPLOY_LOCALE=1` 与 `NO_STRIP=1`；不 strip Parsec 官方闭源 ELF。
7. 生成 `zh_CN.UTF-8` locale 后由 `quick-sharun --make-appimage` 生成 `dist/parsec.AppImage`。

不加入测试 / smoke test 代码，也不通过强制软件解码绕过缺失依赖问题。

## 版本元数据

构建时通过 `Common/build/read_app_version.sh pacman "parsec-bin"` 读取本次实际安装的 `parsec-bin` 版本（去掉 Arch epoch 与 pkgrel），在最终 AppImage 成功生成后通过 `Common/build/save_appimage_version.sh` 写入 `parsec/dist/version.txt`。workflow 以 `SOFTWARE_KEY=parsec` 上传该元数据，并在成功构建后增量写入 `latest/software_versions.json`。

## 中文环境与输入法

### 简体中文 locale

AppImage 内生成独立的 `zh_CN.UTF-8` locale，并设置：

- `LANG=zh_CN.UTF-8`
- `LANGUAGE=zh_CN:zh`
- `LC_CTYPE=zh_CN.UTF-8`
- `LC_MESSAGES=zh_CN.UTF-8`
- `LOCPATH=${SHARUN_DIR}/lib/locale`

这些设置只作用于 AppImage 运行环境，不修改宿主系统的全局 locale。

### Fcitx5 / IBus

Parsec 官方 Linux 依赖列表没有要求 Qt / GTK 输入上下文插件，因此本项目不无依据地塞入 `fcitx5-qt`、`fcitx5-gtk` 或对应 Qt / GTK input context plugin。

构建产物不覆盖 `XMODIFIERS`、`GTK_IM_MODULE` 或 `QT_IM_MODULE`，继续继承宿主图形会话已经配置的 XIM / Fcitx5 / IBus 环境。这样既兼容已配置 Fcitx5 的桌面，也不会把公共 AppImage 强制绑定到某一种输入法框架。

远程 Windows / macOS 主机中的中文输入法仍属于远端系统自身；本节处理的是 Linux Parsec 客户端本地文本输入环境。

### Parsec 官方中文界面

截至 2026-09-14，当前 Parsec Linux 官方设置文档没有列出 Language / 中文界面切换项，也没有确认 Linux 客户端提供官方简体中文 UI。

因此本项目：

- 不修改 Parsec 二进制或资源来强行汉化；
- 不加入第三方翻译补丁；
- `zh_CN.UTF-8` 仅用于 locale 与中文输入兼容；
- 实际 Parsec UI 语言继续由上游程序决定。

如果 Parsec 后续正式加入 Linux 中文界面，当前中文 locale 可以直接作为上游语言选择的基础环境，但仍应以届时官方实现为准。

## 运行与兼容说明

- Linux AppImage 只能作为 Client 连接受支持的 Host；不能把 Linux 机器变成 Parsec Host。
- 官方 Linux 支持基线是 Ubuntu 22.04 LTS Desktop；AppImage 的跨发行版兼容属于本仓库重打包目标，不代表 Parsec 官方扩大了支持范围。
- 图形硬件解码最终仍依赖宿主 GPU、内核 / 用户态显卡驱动及对应硬件能力；AppImage 只封装通用 VA-API loader，不封装某一台机器的 NVIDIA / AMD / Intel 专有驱动。
- OpenGL 运行时由 quick-sharun 按 AnyLinux 路线部署；硬件相关 ICD / 驱动仍按 quick-sharun 与宿主驱动机制处理。
- ALSA / PipeWire 音频按 AUR 依赖和 quick-sharun PipeWire 部署处理。
- Parsec 用户数据仍按上游正常行为写入用户目录中的 `.parsec` 数据目录；本项目不额外创建系统服务、开机启动项或提权逻辑。

### 直接运行

在 Linux 终端进入 AppImage 所在目录后执行：

```bash
# 启动 Parsec Linux 客户端
./parsec.AppImage
```

## 修复与变更记录

### 2026-09-14：新增 Parsec AppImage，并针对 Decoder 空白 / `-17` 补齐解码运行时

- **问题现象：** 旧 AppImage 能登录、发现远端 Windows 主机并完成网络建链，但 Linux Client 的 `Decoder` 下拉框为空；收到视频关键帧后出现 `decode-frame[341] = -17` 并断开。
- **核对结果：** Parsec 当前官方 Linux 文档明确要求 `libavcodec.so.58` 与 `libavutil.so.56`，正常 Decoder 设置应提供 Hardware / Software 等选项；当前 AUR `parsec-bin` 依赖 `ffmpeg4.4`，并将 `libva` 标为硬件加速解码可选依赖。Flathub 当前 Parsec manifest 还确认官方包使用 `/usr/bin/parsecd` 与 `/usr/share/parsec/skel/` 启动资源，并单独构建兼容 libjpeg v8 ABI 的 `libjpeg-turbo`。
- **修改文件：** `parsec/build_parsec.sh`、`parsec/README.md`、`.github/workflows/build.yml`。
- **处理内容：** 新增正式 quick-sharun 构建；显式收集官方 `parsecd-*.so`、FFmpeg 4.4 解码库、VA-API 通用 loader 和官方 skel 资源；加入 OpenGL / PipeWire 运行部署；保留上游二进制不 strip；补充简体中文 locale，并保持宿主 XIM/Fcitx5/IBus 环境。
- **中文界面结论：** 当前 Parsec Linux 官方文档未确认官方中文 UI 或 Language 选择项，因此没有加入非官方汉化。
- **已知状态：** 已完成上游文档、AUR/Flathub 打包元数据与仓库结构的静态核对；新 AppImage 的正式 Actions 构建结果以及 Decoder、实际连接、硬件解码、中文输入效果仍待真实产物验证，不提前标记为已修复验收。


### 2026-09-14：修正 AUR 官方包 desktop / icon 文件名探测

- **故障现象：** 正式 `Build Parsec` Run `#438` 在安装 `parsec-bin 150_104a-1` 完成后报 `错误：未找到 Parsec desktop 文件。`，构建尚未进入 quick-sharun 核心打包阶段。
- **根因：** 构建脚本把 desktop 文件名写死为 `parsec.desktop`；Parsec Linux 包历史上存在 `parsec.desktop` / `parsecd.desktop` 命名差异，因此不能依赖单一固定文件名。图标名称同样可能采用 `parsec*`。
- **修改文件：** `parsec/build_parsec.sh`、`parsec/README.md`。
- **修复内容：** 改为从 `pacman -Ql parsec-bin` 的实际已安装文件清单动态选择 `/usr/share/applications/parsec*.desktop`，并动态选择 hicolor 下的 `parsec*.png` / `parsec*.svg`；保留现有 FFmpeg 4.4、VA-API、中文 locale、输入法策略和 workflow 不变。
- **已知结果：** 已根据 Run `#438` 日志修正此次构建阻断；新提交后的正式 Actions 构建及最终 AppImage 运行结果仍待验证。


### 2026-09-14：实机确认 Decoder 枚举恢复，并补齐 libjpeg8 与硬件解码 backend

- **故障现象：** Run `#440` 重跑成功并生成新 AppImage。真实 Linux 运行确认 `Decoder` 下拉框不再为空，但目前只出现 `Software`；主界面同时提示缺少 `libjpeg8, for image handling`。终端明确出现 `libjpeg.so.8` 无法打开、`Wrong JPEG library version: library is 62, caller expects 80`、VA-API 初始化失败，以及缺少 `libvdpau_va_gl.so`。
- **根因：** `libjpeg-turbo` 虽已安装在构建环境，但旧脚本没有把其真实 `libjpeg.so.8` 作为 dlopen 依赖显式交给 quick-sharun，因此成品运行时回落到了不兼容的 libjpeg ABI。成功构建日志同时显示 AppImage 已带 Mesa VA-API 驱动，但没有 Intel `iHD_drv_video.so`、NVIDIA `nvidia_drv_video.so` 或 `libvdpau_va_gl.so`，因此硬件解码 backend 仍不完整。
- **修改文件：** `parsec/build_parsec.sh`、`parsec/README.md`、根 `README.md`。
- **修复内容：** 显式验证并打包 `libjpeg.so.8`，不使用 ABI 错误的软链接替代；新增 `intel-media-driver`、`libva-nvidia-driver`、`libvdpau-va-gl`，并显式把 `iHD_drv_video.so`、`nvidia_drv_video.so`、`libvdpau_va_gl.so` 交给 quick-sharun。GPU 内核模块与 NVIDIA 专有用户态核心驱动仍由宿主系统提供。
- **已确认结果：** Decoder 从空白恢复为 `Software` 已有真实运行证据，说明 FFmpeg 解码运行时补齐方向有效。
- **待确认事项：** 本次新增的 libjpeg8 与硬件 backend 尚未经过新产物真实运行验证；不能提前宣称黄色 libjpeg8 提示已消失，也不能提前宣称 Hardware / NVIDIA / Intel Decoder 已恢复。


### 2026-09-14：撤下厂商 VA-API / VDPAU backend，修复启动黑屏回归

- **故障现象：** 在显式加入 Intel `iHD_drv_video.so`、NVIDIA `nvidia_drv_video.so` 与 `libvdpau_va_gl.so` 后，新 AppImage 启动时终端显示 libva 成功从 AppImage 内加载 `iHD_drv_video.so`，随后 Parsec 窗口变为纯黑，无法正常使用。
- **根因：** 真实运行证明把构建环境中的厂商视频 backend 固定封装进通用 AppImage 会改变运行时 GPU backend 选择，并覆盖宿主实际图形栈；这与公共 AppImage 需要适配不同 Intel / NVIDIA / AMD 驱动环境的目标冲突。
- **修改文件：** `parsec/build_parsec.sh`、`parsec/README.md`、根 `README.md`。
- **修复内容：** 移除 `intel-media-driver`、`libva-nvidia-driver`、`libvdpau-va-gl` 的打包依赖及 `iHD_drv_video.so`、`nvidia_drv_video.so`、`libvdpau_va_gl.so` 的显式收集与成品检查；保留已经使 Decoder 从空白恢复为 `Software` 的 FFmpeg 4.4 / 通用 libva 基线，以及真实 `libjpeg.so.8` 修复。
- **已确认结果：** 厂商 backend 版本存在真实启动黑屏回归，因此不再作为当前基线。
- **待确认事项：** 新产物需重新确认正常 GUI、黄色 libjpeg8 提示是否消失，以及硬件 Decoder 是否可由宿主驱动栈正常发现；硬件解码仍未标记为已解决。

### 2026-11-28：按两阶段 AUR DEB 标准重写构建脚本

- **修改文件：** `parsec/build_parsec.sh`、`parsec/README.md`、`parsec/docs/template-deviations.md`、`parsec/docs/hardcoded.md`、`parsec/docs/pkgforge-differences.md`。
- **处理内容：** 改用 `Common/arch/install_packages.sh --aur-deb`、`Common/aur/download_deb_source.sh`（显式传入 `--wayback --source-filename 'parsec-bin-{version}.deb'`）与 `Common/archive/extract_archive.sh` 拆分两阶段获取并解包官方 `parsec-linux.deb`；`ICON` 与 `DESKTOP` 改用经官方 DEB 实测确认的固定路径（`/usr/share/icons/hicolor/256x256/apps/parsecd.png` 与 `/usr/share/applications/parsecd.desktop`），移除 `pacman -Ql` 探测与直接 `yay`/`pacman -Q`，版本读取与保存接入公共入口；完整保留 `parsecd-*.so`、FFmpeg 4.4、`libjpeg.so.8`、通用 VA-API、`/usr/share/parsec` 资源与简体中文 locale 基线。

### 2026-09-16：接入统一软件版本元数据

- 最终 AppImage 成功生成后输出 `dist/version.txt`。
- 版本来自本次实际安装的 `parsec-bin`，去掉仅属于 Arch 打包的 epoch / pkgrel。
- workflow 接入 `SOFTWARE_KEY=parsec` 与统一 `software_versions.json`。
- 不改变现有 FFmpeg 4.4、libjpeg v8、VA-API、locale 和 quick-sharun 兼容基线。

## 实机验证

### 2026-11-29：用户实机验证通过

用户已确认 Parsec `150_104a` 实机验证通过。

| 实测项目 | 通过结果 |
| --- | --- |
| 启动与主界面 | 客户端正常启动并登录进入 Computers 主界面，未出现黑屏或 libjpeg8 缺失提示。 |
| 服务连接与认证 | 账号认证与 WebSocket 会话（`kessel-ws-v2.parsec.app`）正常建立。 |

#### 运行观察

- 终端输出 VAAPI 初始化失败及 `libvdpau_va_gl.so` 无法打开的硬件解码回退提示，客户端界面与会话保持正常运行。
- Parsec 原生 Linux 客户端自身未实现中文界面与中文输入支持，与本次 AppImage 重打包配置无关。

## 2026-09-23 自根目录原样迁入

以下原文来自当时根目录 `README.md` 的「当前待处理」，未改写。

- `parsec`：当前 AppImage 已确认 GUI 可正常启动，`libjpeg8` 缺失问题已修复，`Decoder` 已恢复为可用的 `Software`；硬件 Decoder 仍未恢复，VA-API / VDPAU 兼容问题后续继续处理。
