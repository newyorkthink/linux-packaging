# MailMaster AppImage

## 用途与产物

本目录在 Ubuntu 24.04 原生构建环境中，通过公共 AUR 下载入口独立获取官方 MailMaster DEB，使用纯 `linuxdeploy`（无框架插件）与官方 `appimagetool`（Type 2 runtime）封装为 `mailmaster.AppImage`。正式构建入口为 `.github/workflows/build.yml` 的 `Build MailMaster` 独立 Job。

## 打包方式

通过 `Common/apt/install_packages.sh` 安装 Ubuntu 24.04 构建依赖，通过 `Common/aur/download_deb_source.sh` 按 AUR 当前配方独立下载并校验主 DEB（`mailmaster-{version}.deb`），再通过 `Common/archive/extract_archive.sh` 按上游原始布局解包至 `AppDir/opt/mailmaster`。

补齐 Ubuntu 24.04 的 `libnss_wrapper.so`、`libsasl2.so.2`、编译生成的 `libgconf-2.so.4` 桩库与 Qt 5 Fcitx5 输入法模块，禁用不兼容的 XCB GL 集成及旧 Fcitx 插件，应用附件选择器起始目录补丁与 Google OAuth 回调参数规范化补丁，并复用官方 DEB 内置 `mailmaster.desktop` 修正字段及由 `logo.ico` 转换 256×256 PNG 图标；通过 `Common/linuxdeploy/copy_nss_runtime.sh --with-nspr` 部署完整 NSS/NSPR 运行库，生成包内 `zh_CN.UTF-8` locale，单次 `linuxdeploy` 收集主程序、CEF、`libqxcb.so` 与 Fcitx5 依赖后清理 `usr/lib/` 中重复复制的包内私有库。内联 `AppRun` 保持私有 Qt 5 插件路径、主题隔离、工作目录、`--no-sandbox` 与简体中文环境。

- [模板差异与来源](./docs/template-deviations.md)
- [固定配置依据](./docs/hardcoded.md)
- [Google 授权回跳排查记录](./docs/google-oauth-callback.md)
- [打包分类](../Docs/packaging-classification.md#linuxdeploy)

## 运行

下载 Release 中的 `mailmaster.AppImage` 后赋予执行权限并直接运行：

```bash
./mailmaster.AppImage
```

## 实机验证

2026-12-02：基于提交 `ce1cc42` 重新构建的纯 `linuxdeploy`（无框架插件）产物 `mailmaster.AppImage`（版本 `5.0.2.1011`，产物约 `132M`，解包目录约 `353M`）完成实机验收：
- 解包核对确认包内无 GTK3/Adwaita 冗余文件、无 `usr/lib/` 私有库重复打包、全部二进制与插件无缺库，`libmailmaster-oauth.so` 与 `libmailmaster-attachment.so` 均已就位。
- 实机运行确认深色主题、简体中文界面、邮件正文显示与 Fcitx5 中文输入候选框正常。
- Gmail 账号 OAuth 授权最后一步点击“继续”不再出现 `ERR_CONNECTION_REFUSED`，已成功完成授权回调并同步收件箱与 Google 安全提醒邮件。
- 启动或同步完成后静置及最小化到托盘时，各 `mailmaster` 进程 CPU 均回落至 `0%`。

## 版本元数据

构建版本取自本次下载的 DEB。公共入口核对 DEB 版本与 AUR `pkgver` 一致，封装成功后写入 `mailmaster/dist/version.txt`。workflow 上传为 `software-version-mailmaster` 并增量写入 `latest/software_versions.json`。

## 维护说明

- 从 AUR 当前 `.SRCINFO` 读取下载地址、版本和摘要。`mailmaster-{version}.deb` 是主包的缓存文件名规则，AUR 更换镜像时会自动跟随。若配方改变命名规则，需要重新核对选择参数。
- 保持现有程序目录、Qt / CEF 路径和 linuxdeploy 兼容逻辑；未经上游修复与实机复测不得移除 `patches/prepare_oauth_callback.sh`（详见 [Google 授权回跳排查记录](./docs/google-oauth-callback.md)）。
- **启动或收信同步期间短暂高 CPU 属程序既有行为**：刚启动或定时收信同步（刷新动画运行期间），主线程可能会短暂占满约 1 个核心十余秒（原客户端邮件列表重绘未缓存发件人头像与 `/etc/localtime`），同步完成后或最小化到托盘后会自动回落至接近 `0%`，遇到时稍等观察即可，并非死循环或打包异常。
- **包内三个 `.disabled` 插件文件为有意停用**：`opt/mailmaster/plugins/platforminputcontexts/libfcitxplatforminputcontextplugin.so.disabled`（旧版 Fcitx 4 插件）与 `opt/mailmaster/plugins/xcbglintegrations/*.so.disabled`（不兼容的 XCB GL 集成插件）在构建时改名停用；Qt 仅加载 `.so` 后缀，三个文件合计约 `400 KB` 且不影响运行，并非打包异常残留。
- 版本元数据与资产 SHA-256 分离使用。

## 修改记录

### 2026-09-16：接入统一软件版本元数据

- 增加标准 `dist/version.txt`。
- workflow 接入 `SOFTWARE_KEY=mailmaster` 与统一版本清单。

### 2026-11-03：按 quick-sharun 标准整理 AUR 构建

- 故障：[Build MailMaster 日志](https://github.com/newyorkthink/linux-packaging/actions/runs/41263573517/job/124733830878)显示 GitHub Actions 连接山东大学镜像超时，主 DEB 下载失败。
- 处理：构建入口接入公共安装、下载、解包、版本读取和保存脚本。公共多来源选择能力见 [156618d](https://github.com/newyorkthink/linux-packaging/commit/156618d8c5ceab8d0f97c3c9a5c76deca94dcc1f)。主包按 AUR 原摘要校验，Qt 5 / CEF 扁平布局和兼容库继续保留。
- 已核对：从 AUR 所列镜像下载并解包真实 DEB，SHA-256、版本与目录布局匹配。核对了两种 Qt 5 输入法模块所需的 Qt 符号、Bash 语法及 hook 参数传递。
- 构建与发布：[Build MailMaster #1137](https://github.com/newyorkthink/linux-packaging/actions/runs/41554193964/job/125651424164) 已完成 AppImage 构建和发布。当前构建使用 AUR 配方给出的主包地址。

### 2026-11-03：修正附件选择器的起始目录

- 用户实机确认主界面和邮件正文可以显示，搜索框和附件文件名框均能显示中文候选。附件选择器可以打开，但起始目录落在 AppImage 的临时挂载目录。
- 核对 DEB 中的 `libmastercore.so` 后确认，「选择附件」入口向 Qt 传入空目录。Qt 在没有可用的最近目录时会回退到进程工作目录。
- 构建时接入 MailMaster 专属兼容层。仅在「选择附件」收到空目录且当前工作目录是包内 `bin` 时，改用用户主目录。进程工作目录、显式路径和「插入图片」沿用原行为。
- 已核对真实 ELF 的导入与兼容库导出，并用包内 Qt 验证五种目录和窗口标题组合。包含附件补丁的 [Build MailMaster](https://github.com/newyorkthink/linux-packaging/actions/runs/41558186995/job/125662182362) 已完成构建、发布和版本登记。
- 修复后实机复测通过：添加附件窗口默认打开当前用户的主目录。附件文件名框和邮件搜索框均可显示中文候选，主界面、邮件列表和邮件正文正常显示。本次实测范围为附件窗口、输入法候选和界面显示。

### 2026-12-02：迁移至 Ubuntu 24.04 linuxdeploy 打包路线

- 改用 Ubuntu 24.04 原生 runner + `linuxdeploy` + 官方 `appimagetool`（Type 2 runtime）重新打包。
- 沿用 `Common/aur/download_deb_source.sh` 独立下载并校验官方 DEB，保留 `AppDir/opt/mailmaster` 原始布局，补齐 `libnss_wrapper.so`、`libsasl2.so.2`、`libgconf-2.so.4` 桩库、NSS/NSPR 运行库、Ubuntu Qt 5 Fcitx5 插件、包内中文 locale 及适配 `opt/mailmaster` 工作目录的附件选择器补丁。
- 同步将 `.github/appimage-apps.json` 中的 `mailmaster` 调整为 `special` 并在 `.github/workflows/build.yml` 接入 `Build MailMaster`（`ubuntu-24.04`）独立 Job。
- 已完成脚本路径、公共入口调用、工作流配置及全仓 Git 文件模式静态核对。

### 2026-12-02：修复 Qt xcb 平台插件缺库、清理私有库重复打包并精简脚本与 AppRun

- 故障：新版 `mailmaster.AppImage` 实机启动时报错 `Qt: This application failed to start because no Qt platform plugin could be initialized`，核查解包产物确认 `plugins/platforms/libqxcb.so` 缺少 `libxcb-icccm.so.4`、`libxcb-image.so.0`、`libxcb-keysyms.so.1`、`libxcb-render-util.so.0`、`libxcb-xinerama.so.0`、`libxcb-xkb.so.1` 与 `libxkbcommon-x11.so.0`，原因是 `linuxdeploy` 漏传了 `libqxcb.so`；同时 `usr/lib/` 重复复制了 `opt/mailmaster/` 及 `opt/mailmaster/lib/` 内自带的 `libcef.so`、`libQt5*.so.5`、`libicu*.so.56` 等 12 个私有库（约 216 MB 未压缩冗余）。
- 处理：将整理产物阶段的 `linuxdeploy --deploy-deps-only` 精简为单行直接传参并补齐 `libqxcb.so`，随后清理 `usr/lib/` 中与 `opt/mailmaster` 同名的重复私有库；复用官方 DEB 内置的 `mailmaster.desktop` 就地修正字段，精简未链接的 `apt` 包并显式补齐 `libxcb-util1`，删除多余的 `chrome-sandbox` 权限修改；优化 `AppRun` 对齐模板顺序，改用 `exec env LC_ALL=zh_CN.UTF-8 LANG=zh_CN.UTF-8 LANGUAGE=zh_CN:zh`，移除重复的 `QT_QPA_PLATFORM_PLUGIN_PATH` 与 `QT_IM_MODULE` 强制默认值。
- 验证：已完成脚本语法、全仓 Git 文件模式及完整变更核对；重新构建后的实机验证确认主界面、深色主题、中文界面与 Fcitx5 中文候选框均已正常，产物由 `208M` 降至 `152M`，无缺库与重复私有库。

### 2026-12-02：移除多余 GTK 插件改为纯 linuxdeploy，并接入 Gmail OAuth 回调参数规范化兼容层

- 精简原因：全量核查 `opt/mailmaster/` 二进制与插件确认 MailMaster 自带私有 Qt 5.15.2 与 CEF 87，完全不引用 GTK3；移除 `--plugin gtk`、Adwaita 主题解包及 `AppRun` 中的 GTK 变量，显式保留 `libcef.so` 实际依赖的 ATK/Pango/X11 运行库包，并将 `linuxdeploy` 合并为 2 次调用。
- Gmail 故障根因：实机 `--log-net-log` 抓包确认 Google 授权点“继续”后回跳地址为 `http://localhost/?iss=https://accounts.google.com&code=...&scope=...`（RFC 9207 前置 `iss=`）；而 `libmastercore.so` 的 `OnBeforeBrowse`、`OnLoadError` 与取码逻辑均硬编码匹配 `http://localhost/?code=` 并从偏移 `+23` 字节截取授权码，导致漏匹配并直连 `localhost:80` 报 `ERR_CONNECTION_REFUSED`（详情见 [Google 授权回跳排查记录](./docs/google-oauth-callback.md)）。
- 兼容处理：新增 `patches/oauth-callback.c` 与 `patches/prepare_oauth_callback.sh`，仅重定向 `libmastercore.so` 自身对 `cef_string_utf16_to_utf8` 的导入；在遇到 `http://localhost/?<前置参数>&code=<非空值>...` 时原地将 `code=<值>&` 移至查询串首位，字节长度与缓冲区不变，其余字符串不做修改。
- 验证：提交 `ce1cc42` 构建后的 `132M` 产物已完成实机验收，Gmail 授权回跳成功并同步收件箱，界面、输入法与静置 CPU 占用均正常（详见上方「实机验证」）；同时清理附件补丁中的旧 `bin` 路径兼容判断。
