# 上游打包参考索引

本页用于查找当前 AppImage 项目对应的 pkgforge-dev 打包仓库和构建代码，防止调整 `build_*.sh` 时遗漏上游参考。这里的“上游”指 pkgforge-dev 的打包实现，不表示软件开发商的官方打包方案。

## 范围与查阅规则

- 项目范围以 [AppImage 应用清单](../.github/appimage-apps.json) 为准，按本仓库目录名排序；首列链接对应构建脚本。RunImage、Termux 和 `Archive/` 中的归档项目不纳入当前清单。
- 全部当前 AppImage 项目均保留一行。已核实有对应上游仓库和实际构建代码的，填写链接；未查到对应仓库的，两列留空。空白只表示本次未查到，不表示永久不存在，也不免除后续修改前针对当前应用及其别名的查找。
- 本次已核对 pkgforge-dev 的仓库目录，以及填入条目的 README、依赖准备脚本和封装脚本。上游代码链接固定到本次所读 commit，便于定位；需要查看当前实现时从仓库入口进入。这里只确认参考入口，不表示已经审计、测试或采用全部上游代码。
- 修改应用构建脚本前，先查本索引，再阅读对应上游的当前构建代码、相关 workflow、实际调用的 hook / wrapper，以及本仓库应用 README 和已有差异说明。没有单独差异文档时，先阅读现有 README，不为补索引批量创建空文档。
- 上游存在某项处理不等于必须加入。本仓库已确认的采用、未采用和兼容处理继续以对应应用记录及稳定基线为准；拟启用、删除或替换时仍须按 [AGENTS.md](../AGENTS.md) 的必要性判断和授权规则执行。
- 本页覆盖当前各类 AppImage，不表示这些项目都使用 quick-sharun，也不表示全部已标准化；实际打包路线保持各自脚本规定，标准化状态另见 [打包分类](./packaging-classification.md)。

## 项目与上游入口

核对日期：2026-10-30。下表中的依赖、封装和 workflow 均属于同一条目所读的上游 commit。

Gemini 条目于 2026-11-02 单独复核，源码快照与本仓库应用差异文档保持一致。

DingTalk 条目于 2026-11-02 按 dingtalk、ding-talk 单独复核，未查到对应 pkgforge-dev 仓库，两列继续留空；当前官方 DEB 来源和专属处理见该行的应用说明。

TradingView 条目于 2026-11-02 按应用名及 trading-view 别名单独复核，未查到对应 pkgforge-dev 仓库，两列继续留空；实际来源和模板差异见该行的应用说明。

Obsidian 条目于 2026-11-08 单独复核，更新依赖、封装及 workflow 的固定源码链接。

Falkon 条目于 2026-11-26 按 `falkon`、`qupzilla` 单独复核，未查到对应 pkgforge-dev 仓库，两列继续留空；当前模板差异与固定配置见该行的应用说明。

Keyviz 条目于 2026-11-27 按 `keyviz` 单独复核，未查到对应 pkgforge-dev 仓库，两列继续留空；当前专用流程与固定配置见该行的应用说明。

Modern CSV 条目于 2026-11-27 按 `moderncsv`、`modern-csv` 单独复核，未查到对应 pkgforge-dev 仓库，两列继续留空；当前官方 APT 源、Qt 6.8.3 保留方案与 Debian Trixie 兼容插件依据见该行的应用说明。

SimpleScreenRecorder 条目于 2026-11-28 按 `simplescreenrecorder`、`ssr` 单独复核，未查到对应 pkgforge-dev 仓库，两列继续留空；当前 AUR Qt6 来源与模板差异见该行的应用说明。

Mission Center 条目于 2026-11-28 按 `mission-center`、`missioncenter` 单独复核，未查到对应 pkgforge-dev 仓库（[Anylinux-AppImages#330](https://github.com/pkgforge-dev/Anylinux-AppImages/issues/330) 已因上游自行采用 `quick-sharun` 而关闭），两列继续留空；模板差异见该行链接。

Escrcpy 条目于 2026-11-28 按 `escrcpy` 单独复核，未查到对应 pkgforge-dev 仓库，两列继续留空；上游官方 x86_64 AppImage 同步流程见该行 README。

2026-11-29 在 `pkgforge-dev` 检索 `sunshine`，未找到对应打包仓库，仓库和构建代码两列继续留空。固定归档包的专用流程见该行的模板差异说明。

2026-11-29 在 `pkgforge-dev` 检索 `freedownloadmanager`、`fdm` 和完整产品名，未找到对应打包仓库，仓库和构建代码两列继续留空。官方 DEB 的私有库隔离方式见该行的模板差异说明。

2026-11-29 在 `pkgforge-dev` 检索 `trae`，未找到对应打包仓库，仓库和构建代码两列继续留空。官方 tar 包的下载来源及处理见该行的模板差异说明。

2026-11-29 在 `pkgforge-dev` 检索 `wps`、`wps-office` 和 `wps-office-cn`，未找到对应打包仓库。仓库和构建代码两列继续留空，国内版 `office6` 的打包方式见该行的模板差异说明。

2026-12-02 在 `pkgforge-dev` 检索 `filezilla`，未找到对应正式打包仓库（仅存在上游请求 Issue），仓库和构建代码两列继续留空；当前 Ubuntu 24.04 `linuxdeploy` 来源与专属差异见该行的说明链接。

2026-12-11 在 `pkgforge-dev` 检索 `ipcheck` 与 `ai-ipcheck`，未找到对应打包仓库，仓库和构建代码两列留空；当前 Ubuntu 24.04 `linuxdeploy` 来源、专属差异与实机验证见该行的说明链接。

| 本仓库项目 | 上游打包仓库 | 上游构建代码 | 本仓库说明 |
| --- | --- | --- | --- |
| [adspower-global](../adspower-global/build_adspower-global.sh) |  |  | [README](../adspower-global/README.md) |
| [aionui](../aionui/build_aionui.sh) |  |  | [README](../aionui/README.md) |
| [alacritty](../alacritty/build_alacritty.sh) | [alacritty-AppImage](https://github.com/pkgforge-dev/alacritty-AppImage) | [依赖](https://github.com/pkgforge-dev/alacritty-AppImage/blob/c0ed6bc3a790a581ec568f2d099aba14ab8cb30f/get-dependencies.sh) · [封装](https://github.com/pkgforge-dev/alacritty-AppImage/blob/c0ed6bc3a790a581ec568f2d099aba14ab8cb30f/make-appimage.sh) · [workflow](https://github.com/pkgforge-dev/alacritty-AppImage/blob/c0ed6bc3a790a581ec568f2d099aba14ab8cb30f/.github/workflows/appimage.yml) | [README](../alacritty/README.md) |
| [alttab](../alttab/build_alttab.sh) |  |  | [README](../alttab/README.md) |
| [android-tools](../android-tools/build_android-tools.sh) | [android-tools-AppImage](https://github.com/pkgforge-dev/android-tools-AppImage) | [依赖](https://github.com/pkgforge-dev/android-tools-AppImage/blob/984ef55eec0461c370c728353405c36a9ce6839e/get-dependencies.sh) · [封装](https://github.com/pkgforge-dev/android-tools-AppImage/blob/984ef55eec0461c370c728353405c36a9ce6839e/make-appimage.sh) · [workflow](https://github.com/pkgforge-dev/android-tools-AppImage/blob/984ef55eec0461c370c728353405c36a9ce6839e/.github/workflows/appimage.yml) | [上游取舍](../android-tools/docs/pkgforge-differences.md) · [模板差异](../android-tools/docs/template-deviations.md) · [固定配置](../android-tools/docs/hardcoded.md) · [README](../android-tools/README.md) |
| [antigravity](../antigravity/build_antigravity.sh) | [Antigravity-AppImage](https://github.com/pkgforge-dev/Antigravity-AppImage) | [依赖](https://github.com/pkgforge-dev/Antigravity-AppImage/blob/0aebfce24807ec0b6c2388305e604da5102ea4f8/get-dependencies.sh) · [封装](https://github.com/pkgforge-dev/Antigravity-AppImage/blob/0aebfce24807ec0b6c2388305e604da5102ea4f8/make-appimage.sh) · [workflow](https://github.com/pkgforge-dev/Antigravity-AppImage/blob/0aebfce24807ec0b6c2388305e604da5102ea4f8/.github/workflows/appimage.yml) | [上游差异](../antigravity/docs/pkgforge-differences.md) · [模板差异](../antigravity/docs/template-deviations.md) · [README](../antigravity/README.md) |
| [antigravity-ide](../antigravity-ide/build_antigravity-ide.sh) | [Antigravity-IDE-AppImage](https://github.com/pkgforge-dev/Antigravity-IDE-AppImage) | [依赖](https://github.com/pkgforge-dev/Antigravity-IDE-AppImage/blob/d4297876ff865da85f0dff592cc6ab39b51563f0/get-dependencies.sh) · [封装](https://github.com/pkgforge-dev/Antigravity-IDE-AppImage/blob/d4297876ff865da85f0dff592cc6ab39b51563f0/make-appimage.sh) · [workflow](https://github.com/pkgforge-dev/Antigravity-IDE-AppImage/blob/d4297876ff865da85f0dff592cc6ab39b51563f0/.github/workflows/appimage.yml) | [上游差异](../antigravity-ide/docs/pkgforge-differences.md) · [模板差异](../antigravity-ide/docs/template-deviations.md) · [README](../antigravity-ide/README.md) |
| [binance](../binance/build_binance.sh) |  |  | [README](../binance/README.md) |
| [bluemail](../bluemail/build_bluemail.sh) |  |  | [README](../bluemail/README.md) |
| [cc-switch](../cc-switch/build_cc-switch.sh) |  |  | [模板差异](../cc-switch/docs/template-deviations.md) · [README](../cc-switch/README.md) |
| [chatgpt](../chatgpt/build_chatgpt.sh) | [ChatGPT-Desktop-AppImage](https://github.com/pkgforge-dev/ChatGPT-Desktop-AppImage) | [依赖](https://github.com/pkgforge-dev/ChatGPT-Desktop-AppImage/blob/0e52cadeafc0229ea9a55415a70a2abc00d0bf07/get-dependencies.sh) · [封装](https://github.com/pkgforge-dev/ChatGPT-Desktop-AppImage/blob/0e52cadeafc0229ea9a55415a70a2abc00d0bf07/make-appimage.sh) · [workflow](https://github.com/pkgforge-dev/ChatGPT-Desktop-AppImage/blob/0e52cadeafc0229ea9a55415a70a2abc00d0bf07/.github/workflows/appimage.yml) | [上游差异](../chatgpt/docs/pkgforge-differences.md) · [模板差异](../chatgpt/docs/template-deviations.md) · [README](../chatgpt/README.md) |
| [chromium](../chromium/build_chromium.sh) |  |  | [README](../chromium/README.md) |
| [claude-desktop](../claude-desktop/build_claude-desktop.sh) | [Claude-Desktop-AppImage](https://github.com/pkgforge-dev/Claude-Desktop-AppImage) | [依赖](https://github.com/pkgforge-dev/Claude-Desktop-AppImage/blob/6dd10c7dffd99206b5dbcb25f3676a702aace8c2/get-dependencies.sh) · [封装](https://github.com/pkgforge-dev/Claude-Desktop-AppImage/blob/6dd10c7dffd99206b5dbcb25f3676a702aace8c2/make-appimage.sh) · [workflow](https://github.com/pkgforge-dev/Claude-Desktop-AppImage/blob/6dd10c7dffd99206b5dbcb25f3676a702aace8c2/.github/workflows/appimage.yml) | [上游差异](../claude-desktop/docs/pkgforge-differences.md) · [模板差异](../claude-desktop/docs/template-deviations.md) · [README](../claude-desktop/README.md) |
| [copyq](../copyq/build_copyq.sh) | [CopyQ-AppImage](https://github.com/pkgforge-dev/CopyQ-AppImage) | [依赖](https://github.com/pkgforge-dev/CopyQ-AppImage/blob/f7de79ddd826a17c3a53508b7ab87252f2b14da9/get-dependencies.sh) · [封装](https://github.com/pkgforge-dev/CopyQ-AppImage/blob/f7de79ddd826a17c3a53508b7ab87252f2b14da9/make-appimage.sh) · [workflow](https://github.com/pkgforge-dev/CopyQ-AppImage/blob/f7de79ddd826a17c3a53508b7ab87252f2b14da9/.github/workflows/appimage.yml) | [上游差异](../copyq/docs/pkgforge-differences.md) · [模板差异](../copyq/docs/template-deviations.md) · [README](../copyq/README.md) |
| [dconf-editor](../dconf-editor/build_dconf-editor.sh) |  |  | [README](../dconf-editor/README.md) |
| [deepseek-harness-desktop](../deepseek-harness-desktop/build_deepseek-harness-desktop.sh) |  |  | [模板差异](../deepseek-harness-desktop/docs/template-deviations.md) · [README](../deepseek-harness-desktop/README.md) |
| [deskflow](../deskflow/build_deskflow.sh) |  |  | [模板差异](../deskflow/docs/template-deviations.md) · [README](../deskflow/README.md) |
| [dingtalk](../dingtalk/build_dingtalk.sh) |  |  | [模板差异](../dingtalk/docs/template-deviations.md) · [固定参数](../dingtalk/docs/hardcoded.md) · [README](../dingtalk/README.md) |
| [escrcpy](../escrcpy/build_escrcpy.sh) |  |  | [README](../escrcpy/README.md) |
| [falkon](../falkon/build_falkon.sh) |  |  | [模板差异](../falkon/docs/template-deviations.md) · [固定配置](../falkon/docs/hardcoded.md) · [README](../falkon/README.md) |
| [feishu](../feishu/build_feishu.sh) |  |  | [模板差异](../feishu/docs/template-deviations.md) · [固定配置](../feishu/docs/hardcoded.md) · [README](../feishu/README.md) |
| [file-roller](../file-roller/build_file-roller.sh) |  |  | [模板差异](../file-roller/docs/template-deviations.md) · [README](../file-roller/README.md) |
| [filezilla](../filezilla/build_filezilla.sh) |  |  | [模板差异](../filezilla/docs/template-deviations.md) · [固定配置](../filezilla/docs/hardcoded.md) · [README](../filezilla/README.md) |
| [firefox](../firefox/build_firefox.sh) | [Firefox-AppImage](https://github.com/pkgforge-dev/Firefox-AppImage) | [依赖](https://github.com/pkgforge-dev/Firefox-AppImage/blob/3352850f58ae63418595f3a9e148f51a02af1aeb/get-dependencies.sh) · [封装](https://github.com/pkgforge-dev/Firefox-AppImage/blob/3352850f58ae63418595f3a9e148f51a02af1aeb/make-appimage.sh) · [workflow](https://github.com/pkgforge-dev/Firefox-AppImage/blob/3352850f58ae63418595f3a9e148f51a02af1aeb/.github/workflows/appimage.yml) | [上游取舍](../firefox/docs/pkgforge-differences.md) · [模板差异](../firefox/docs/template-deviations.md) · [固定配置](../firefox/docs/hardcoded.md) · [README](../firefox/README.md) |
| [folo](../folo/build_folo.sh) |  |  | [README](../folo/README.md) |
| [freedownloadmanager](../freedownloadmanager/build_freedownloadmanager.sh) |  |  | [模板差异](../freedownloadmanager/docs/template-deviations.md) · [README](../freedownloadmanager/README.md) |
| [freerdp](../freerdp/build_freerdp.sh) |  |  | [模板差异](../freerdp/docs/template-deviations.md) · [README](../freerdp/README.md) |
| [gemini](../gemini/build_gemini.sh) | [Gemini-Desktop-AppImage](https://github.com/pkgforge-dev/Gemini-Desktop-AppImage) | [依赖](https://github.com/pkgforge-dev/Gemini-Desktop-AppImage/blob/e7bf2237e223c0cb8b2625dfdd0b1d2f211ccabc/get-dependencies.sh) · [封装](https://github.com/pkgforge-dev/Gemini-Desktop-AppImage/blob/e7bf2237e223c0cb8b2625dfdd0b1d2f211ccabc/make-appimage.sh) · [workflow](https://github.com/pkgforge-dev/Gemini-Desktop-AppImage/blob/e7bf2237e223c0cb8b2625dfdd0b1d2f211ccabc/.github/workflows/appimage.yml) | [上游差异](../gemini/docs/pkgforge-differences.md) · [模板差异](../gemini/docs/template-deviations.md) · [固定参数](../gemini/docs/hardcoded.md) · [README](../gemini/README.md) |
| [gitkraken](../gitkraken/build_gitkraken.sh) |  |  | [README](../gitkraken/README.md) |
| [goldendict](../goldendict/build_goldendict.sh) |  |  | [README](../goldendict/README.md) |
| [grok-app](../grok-app/build_grok-app.sh) |  |  | [模板差异](../grok-app/docs/template-deviations.md) · [README](../grok-app/README.md) |
| [grok-bot](../grok-bot/build_grok-bot.sh) |  |  | [模板差异](../grok-bot/docs/template-deviations.md) · [README](../grok-bot/README.md) |
| [gufw](../gufw/build_gufw.sh) |  |  | [模板差异](../gufw/docs/template-deviations.md) · [固定配置](../gufw/docs/hardcoded.md) · [README](../gufw/README.md) |
| [hermes-desktop](../hermes-desktop/build_hermes-desktop.sh) |  |  | [README](../hermes-desktop/README.md) |
| [htop](../htop/build_htop.sh) | [htop-AppImage](https://github.com/pkgforge-dev/htop-AppImage) | [依赖](https://github.com/pkgforge-dev/htop-AppImage/blob/138bc266d885f0ac987921a99417aa1278169b76/get-dependencies.sh) · [封装](https://github.com/pkgforge-dev/htop-AppImage/blob/138bc266d885f0ac987921a99417aa1278169b76/make-appimage.sh) · [workflow](https://github.com/pkgforge-dev/htop-AppImage/blob/138bc266d885f0ac987921a99417aa1278169b76/.github/workflows/appimage.yml) | [上游差异](../htop/docs/pkgforge-differences.md) · [模板差异](../htop/docs/template-deviations.md) · [README](../htop/README.md) |
| [i3wm](../i3wm/build_i3wm.sh) |  |  | [模板差异](../i3wm/docs/template-deviations.md) · [README](../i3wm/README.md) |
| [ipcheck](../ipcheck/build_ipcheck.sh) |  |  | [模板差异](../ipcheck/docs/template-deviations.md) · [README](../ipcheck/README.md) |
| [joplin](../joplin/build_joplin.sh) | [Joplin-Desktop-AppImage](https://github.com/pkgforge-dev/Joplin-Desktop-AppImage) | [依赖](https://github.com/pkgforge-dev/Joplin-Desktop-AppImage/blob/8fbdda883b6d276938d7b67a237032e0282a7252/get-dependencies.sh) · [封装](https://github.com/pkgforge-dev/Joplin-Desktop-AppImage/blob/8fbdda883b6d276938d7b67a237032e0282a7252/make-appimage.sh) · [workflow](https://github.com/pkgforge-dev/Joplin-Desktop-AppImage/blob/8fbdda883b6d276938d7b67a237032e0282a7252/.github/workflows/appimage.yml) | [README](../joplin/README.md) |
| [kde-suite](../kde-suite/build_kde_suite.sh) |  |  | [README](../kde-suite/README.md) |
| [keepass](../keepass/build_keepass.sh) |  |  | [README](../keepass/README.md) |
| [keepassxc](../keepassxc/build_keepassxc.sh) | [KeePassXC-AppImage-Enhanced](https://github.com/pkgforge-dev/KeePassXC-AppImage-Enhanced) | [依赖](https://github.com/pkgforge-dev/KeePassXC-AppImage-Enhanced/blob/b269e163fc3e47d3ccac95349c70f4642296b3ad/get-dependencies.sh) · [封装](https://github.com/pkgforge-dev/KeePassXC-AppImage-Enhanced/blob/b269e163fc3e47d3ccac95349c70f4642296b3ad/make-appimage.sh) · [workflow](https://github.com/pkgforge-dev/KeePassXC-AppImage-Enhanced/blob/b269e163fc3e47d3ccac95349c70f4642296b3ad/.github/workflows/appimage.yml) | [上游差异](../keepassxc/docs/pkgforge-differences.md) · [模板差异](../keepassxc/docs/template-deviations.md) · [README](../keepassxc/README.md) |
| [keyviz](../keyviz/build_keyviz.sh) |  |  | [模板差异](../keyviz/docs/template-deviations.md) · [固定配置](../keyviz/docs/hardcoded.md) · [README](../keyviz/README.md) |
| [kitty](../kitty/build_kitty.sh) |  |  | [README](../kitty/README.md) |
| [linux-wifi-hotspot](../linux-wifi-hotspot/build_linux-wifi-hotspot.sh) |  |  | [模板差异](../linux-wifi-hotspot/docs/template-deviations.md) · [固定配置](../linux-wifi-hotspot/docs/hardcoded.md) · [README](../linux-wifi-hotspot/README.md) |
| [macchanger](../macchanger/build_macchanger.sh) |  |  | [模板差异](../macchanger/docs/template-deviations.md) · [README](../macchanger/README.md) |
| [mailmaster](../mailmaster/build_mailmaster.sh) |  |  | [模板差异](../mailmaster/docs/template-deviations.md) · [固定参数](../mailmaster/docs/hardcoded.md) · [README](../mailmaster/README.md) |
| [mediacenter](../mediacenter/build_mediacenter.sh) |  |  | [模板差异](../mediacenter/docs/template-deviations.md) · [README](../mediacenter/README.md) |
| [mediainfo](../mediainfo/build_mediainfo_linuxdeploy.sh) |  |  | [README](../mediainfo/README.md) |
| [mission-center](../mission-center/build_mission-center.sh) |  |  | [模板差异](../mission-center/docs/template-deviations.md) · [README](../mission-center/README.md) |
| [moderncsv](../moderncsv/build_moderncsv.sh) |  |  | [模板差异](../moderncsv/docs/template-deviations.md) · [固定配置](../moderncsv/docs/hardcoded.md) · [README](../moderncsv/README.md) |
| [mpv](../mpv/build_mpv.sh) | [mpv-AppImage](https://github.com/pkgforge-dev/mpv-AppImage) | [依赖](https://github.com/pkgforge-dev/mpv-AppImage/blob/953226d87422e9ef2307afacd2e049b1ee0a7f56/get-dependencies.sh) · [封装](https://github.com/pkgforge-dev/mpv-AppImage/blob/953226d87422e9ef2307afacd2e049b1ee0a7f56/make-appimage.sh) · [workflow](https://github.com/pkgforge-dev/mpv-AppImage/blob/953226d87422e9ef2307afacd2e049b1ee0a7f56/.github/workflows/appimage.yml) | [上游差异](../mpv/docs/pkgforge-differences.md) · [模板差异](../mpv/docs/template-deviations.md) · [README](../mpv/README.md) |
| [newsboat](../newsboat/build_newsboat.sh) |  |  | [模板差异](../newsboat/docs/template-deviations.md) · [README](../newsboat/README.md) |
| [nvtop](../nvtop/build_nvtop.sh) |  |  | [README](../nvtop/README.md) |
| [obs-studio](../obs-studio/build_obs-studio.sh) | [OBS-Studio-AppImage](https://github.com/pkgforge-dev/OBS-Studio-AppImage) | [依赖](https://github.com/pkgforge-dev/OBS-Studio-AppImage/blob/8c17c157a498876f75b84cb0a30307aba641b396/get-dependencies.sh) · [封装](https://github.com/pkgforge-dev/OBS-Studio-AppImage/blob/8c17c157a498876f75b84cb0a30307aba641b396/make-appimage.sh) · [workflow](https://github.com/pkgforge-dev/OBS-Studio-AppImage/blob/8c17c157a498876f75b84cb0a30307aba641b396/.github/workflows/appimage.yml) | [上游差异](../obs-studio/docs/pkgforge-differences.md) · [模板差异](../obs-studio/docs/template-deviations.md) · [README](../obs-studio/README.md) |
| [obsidian](../obsidian/build_obsidian.sh) | [Obsidian-AppImage-Enhanced](https://github.com/pkgforge-dev/Obsidian-AppImage-Enhanced) | [依赖](https://github.com/pkgforge-dev/Obsidian-AppImage-Enhanced/blob/138798b2139d4cafd8e3f86ada4c804397585a2a/get-dependencies.sh) · [封装](https://github.com/pkgforge-dev/Obsidian-AppImage-Enhanced/blob/138798b2139d4cafd8e3f86ada4c804397585a2a/make-appimage.sh) · [workflow](https://github.com/pkgforge-dev/Obsidian-AppImage-Enhanced/blob/138798b2139d4cafd8e3f86ada4c804397585a2a/.github/workflows/appimage.yml) | [上游取舍](../obsidian/docs/pkgforge-differences.md) · [模板差异](../obsidian/docs/template-deviations.md) · [README](../obsidian/README.md) |
| [parsec](../parsec/build_parsec.sh) | [parsec-AppImage](https://github.com/pkgforge-dev/parsec-AppImage) | [依赖](https://github.com/pkgforge-dev/parsec-AppImage/blob/312e92ecd1dea7948a9e331f6ae31bb2e88df882/get-dependencies.sh) · [封装](https://github.com/pkgforge-dev/parsec-AppImage/blob/312e92ecd1dea7948a9e331f6ae31bb2e88df882/make-appimage.sh) · [workflow](https://github.com/pkgforge-dev/parsec-AppImage/blob/312e92ecd1dea7948a9e331f6ae31bb2e88df882/.github/workflows/appimage.yml) | [上游差异](../parsec/docs/pkgforge-differences.md) · [模板差异](../parsec/docs/template-deviations.md) · [固定配置](../parsec/docs/hardcoded.md) · [README](../parsec/README.md) |
| [pcmanfm-qt](../pcmanfm-qt/build_pcmanfm-qt.sh) |  |  | [模板差异](../pcmanfm-qt/docs/template-deviations.md) · [README](../pcmanfm-qt/README.md) |
| [peazip](../peazip/build_peazip.sh) |  |  | [README](../peazip/README.md) |
| [picom](../picom/build_picom.sh) |  |  | [模板差异](../picom/docs/template-deviations.md) · [README](../picom/README.md) |
| [poppler-utils](../poppler-utils/build_poppler-utils.sh) |  |  | [README](../poppler-utils/README.md) |
| [qq](../qq/build_qq.sh) | [QQ-AppImage-Enhanced](https://github.com/pkgforge-dev/QQ-AppImage-Enhanced) | [依赖](https://github.com/pkgforge-dev/QQ-AppImage-Enhanced/blob/5528ba5a939ef5de2f13dc6d6f0d2c407cf7feb8/get-dependencies.sh) · [封装](https://github.com/pkgforge-dev/QQ-AppImage-Enhanced/blob/5528ba5a939ef5de2f13dc6d6f0d2c407cf7feb8/make-appimage.sh) · [hook](https://github.com/pkgforge-dev/QQ-AppImage-Enhanced/blob/5528ba5a939ef5de2f13dc6d6f0d2c407cf7feb8/AppDir/bin/90-qq-wayland.hook) · [workflow](https://github.com/pkgforge-dev/QQ-AppImage-Enhanced/blob/5528ba5a939ef5de2f13dc6d6f0d2c407cf7feb8/.github/workflows/appimage.yml) | [README](../qq/README.md) |
| [rainlendar2](../rainlendar2/build_rainlendar2.sh) |  |  | [README](../rainlendar2/README.md) |
| [rvncconnect](../rvncconnect/build_rvncconnect.sh) |  |  | [README](../rvncconnect/README.md) |
| [remmina](../remmina/build_remmina.sh) |  |  | [README](../remmina/README.md) |
| [ripdrag](../ripdrag/build_ripdrag.sh) |  |  | [README](../ripdrag/README.md) |
| [rofi](../rofi/build_rofi.sh) | [rofi-AppImage](https://github.com/pkgforge-dev/rofi-AppImage) | [依赖](https://github.com/pkgforge-dev/rofi-AppImage/blob/84953049a6ef24a02b722e4072c6dbc3e8d4fca9/get-dependencies.sh) · [封装](https://github.com/pkgforge-dev/rofi-AppImage/blob/84953049a6ef24a02b722e4072c6dbc3e8d4fca9/make-appimage.sh) · [hook](https://github.com/pkgforge-dev/rofi-AppImage/blob/84953049a6ef24a02b722e4072c6dbc3e8d4fca9/AppDir/bin/rofi-datadir.src.hook) · [workflow](https://github.com/pkgforge-dev/rofi-AppImage/blob/84953049a6ef24a02b722e4072c6dbc3e8d4fca9/.github/workflows/appimage.yml) | [上游差异](../rofi/docs/pkgforge-differences.md) · [模板差异](../rofi/docs/template-deviations.md) · [README](../rofi/README.md) |
| [rustdesk](../rustdesk/build_rustdesk.sh) | [RustDesk-AppImage-Enhanced](https://github.com/pkgforge-dev/RustDesk-AppImage-Enhanced) | [依赖](https://github.com/pkgforge-dev/RustDesk-AppImage-Enhanced/blob/cd7be288ae6be5fda55937b1c0afd77a53f77ffa/get-dependencies.sh) · [封装](https://github.com/pkgforge-dev/RustDesk-AppImage-Enhanced/blob/cd7be288ae6be5fda55937b1c0afd77a53f77ffa/make-appimage.sh) · [workflow](https://github.com/pkgforge-dev/RustDesk-AppImage-Enhanced/blob/cd7be288ae6be5fda55937b1c0afd77a53f77ffa/.github/workflows/appimage.yml) | [README](../rustdesk/README.md) |
| [simplescreenrecorder](../simplescreenrecorder/build_simplescreenrecorder.sh) |  |  | [模板差异](../simplescreenrecorder/docs/template-deviations.md) · [README](../simplescreenrecorder/README.md) |
| [smooth-scroll](../smooth-scroll/build_smooth-scroll.sh) |  |  | [模板差异](../smooth-scroll/docs/template-deviations.md) · [README](../smooth-scroll/README.md) |
| [smplayer](../smplayer/build_smplayer.sh) |  |  | [README](../smplayer/README.md) |
| [st](../st/build_st.sh) | [st-AppImage](https://github.com/pkgforge-dev/st-AppImage) | [依赖](https://github.com/pkgforge-dev/st-AppImage/blob/e994638f6786bfdee6d147d6e0e9a476a3ce2119/get-dependencies.sh) · [封装](https://github.com/pkgforge-dev/st-AppImage/blob/e994638f6786bfdee6d147d6e0e9a476a3ce2119/make-appimage.sh) · [workflow](https://github.com/pkgforge-dev/st-AppImage/blob/e994638f6786bfdee6d147d6e0e9a476a3ce2119/.github/workflows/appimage.yml) | [README](../st/README.md) |
| [stacer](../stacer/build_stacer.sh) |  |  | [模板差异](../stacer/docs/template-deviations.md) · [README](../stacer/README.md) |
| [stacher](../stacher/build_stacher.sh) |  |  | [README](../stacher/README.md) |
| [sunshine](../sunshine/build_sunshine.sh) |  |  | [模板差异](../sunshine/docs/template-deviations.md) · [README](../sunshine/README.md) |
| [tencent-docs](../tencent-docs/build_tencent-docs.sh) |  |  | [模板差异](../tencent-docs/docs/template-deviations.md) · [固定配置](../tencent-docs/docs/hardcoded.md) · [README](../tencent-docs/README.md) |
| [tradingview](../tradingview/build_tradingview.sh) |  |  | [模板差异](../tradingview/docs/template-deviations.md) · [固定参数](../tradingview/docs/hardcoded.md) · [README](../tradingview/README.md) |
| [trae](../trae/build_trae.sh) |  |  | [模板差异](../trae/docs/template-deviations.md) · [README](../trae/README.md) |
| [v2rayn](../v2rayn/build_v2rayn.sh) |  |  | [README](../v2rayn/README.md) |
| [ventoy](../ventoy/build_ventoy.sh) |  |  | [README](../ventoy/README.md) |
| [virt-manager](../virt-manager/build_virt-manager.sh) | [virt-manager-AppImage](https://github.com/pkgforge-dev/virt-manager-AppImage)<br>[QEMU-AppImage](https://github.com/pkgforge-dev/QEMU-AppImage) | [封装](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/9440bc1d16a7ab35e6afce33e555e6986951e8a3/make-appimage.sh) · [workflow](https://github.com/pkgforge-dev/virt-manager-AppImage/blob/9440bc1d16a7ab35e6afce33e555e6986951e8a3/.github/workflows/blank.yml)<br>[依赖](https://github.com/pkgforge-dev/QEMU-AppImage/blob/9be8c9d4817443aae3301dfb22ba8de735013e2b/get-dependencies.sh) · [封装](https://github.com/pkgforge-dev/QEMU-AppImage/blob/9be8c9d4817443aae3301dfb22ba8de735013e2b/make-appimage.sh) · [workflow](https://github.com/pkgforge-dev/QEMU-AppImage/blob/9be8c9d4817443aae3301dfb22ba8de735013e2b/.github/workflows/appimage.yml) | [上游差异](../virt-manager/docs/pkgforge-differences.md) · [模板差异](../virt-manager/docs/template-deviations.md) · [README](../virt-manager/README.md) |
| [vncviewer](../vncviewer/build_vncviewer.sh) |  |  | [README](../vncviewer/README.md) |
| [vscode](../vscode/build_vscode.sh) | [Visual-Studio-Code-AppImage](https://github.com/pkgforge-dev/Visual-Studio-Code-AppImage) | [依赖](https://github.com/pkgforge-dev/Visual-Studio-Code-AppImage/blob/0016f8465bfeb37d7bb557eeab0c8469a41cf0de/get-dependencies.sh) · [封装](https://github.com/pkgforge-dev/Visual-Studio-Code-AppImage/blob/0016f8465bfeb37d7bb557eeab0c8469a41cf0de/make-appimage.sh) · [workflow](https://github.com/pkgforge-dev/Visual-Studio-Code-AppImage/blob/0016f8465bfeb37d7bb557eeab0c8469a41cf0de/.github/workflows/appimage.yml) | [模板差异](../vscode/docs/template-deviations.md) · [README](../vscode/README.md) |
| [webcamoid](../webcamoid/build_webcamoid.sh) | [Webcamoid-AppImage](https://github.com/pkgforge-dev/Webcamoid-AppImage) | [依赖](https://github.com/pkgforge-dev/Webcamoid-AppImage/blob/37f0b62153fab6db90a48e6a3af879198c573c13/get-dependencies.sh) · [封装](https://github.com/pkgforge-dev/Webcamoid-AppImage/blob/37f0b62153fab6db90a48e6a3af879198c573c13/make-appimage.sh) · [workflow](https://github.com/pkgforge-dev/Webcamoid-AppImage/blob/37f0b62153fab6db90a48e6a3af879198c573c13/.github/workflows/appimage.yml) | [README](../webcamoid/README.md) |
| [wechat](../wechat/build_wechat.sh) |  |  | [README](../wechat/README.md) |
| [wemeet](../wemeet/build_wemeet.sh) | [weemeet-AppImage](https://github.com/pkgforge-dev/weemeet-AppImage) | [依赖](https://github.com/pkgforge-dev/weemeet-AppImage/blob/086708bd1e659138bd4d5bf999bce122e6ab5408/get-dependencies.sh) · [封装](https://github.com/pkgforge-dev/weemeet-AppImage/blob/086708bd1e659138bd4d5bf999bce122e6ab5408/make-appimage.sh) · [workflow](https://github.com/pkgforge-dev/weemeet-AppImage/blob/086708bd1e659138bd4d5bf999bce122e6ab5408/.github/workflows/appimage.yml) | [README](../wemeet/README.md) |
| [wine](../wine/build_wine.sh) | [wine-AppImage](https://github.com/pkgforge-dev/wine-AppImage) | [依赖](https://github.com/pkgforge-dev/wine-AppImage/blob/07db43971828cd271e242cec654fb96fa52feef5/get-dependencies.sh) · [封装](https://github.com/pkgforge-dev/wine-AppImage/blob/a28813d67ea1ee9c8902dd0f003469f6b70b50b1/make-appimage.sh) · [workflow](https://github.com/pkgforge-dev/wine-AppImage/blob/92e6fb80924a6dae3fe6e61bbfa3d958fc7f1693/.github/workflows/appimage.yml) | [模板差异](../wine/docs/template-deviations.md) · [上游差异](../wine/docs/pkgforge-differences.md) · [README](../wine/README.md) |
| [workbuddy](../workbuddy/build_workbuddy.sh) |  |  | [模板差异](../workbuddy/docs/template-deviations.md) · [README](../workbuddy/README.md) |
| [wps-office-cn](../wps-office-cn/build_wps-office-cn.sh) |  |  | [模板差异](../wps-office-cn/docs/template-deviations.md) · [README](../wps-office-cn/README.md) |
| [xberg](../xberg/build_xberg.sh) |  |  | [模板差异](../xberg/docs/template-deviations.md) · [README](../xberg/README.md) |
| [xephyr](../xephyr/build_xephyr.sh) |  |  | [模板差异](../xephyr/docs/template-deviations.md) · [README](../xephyr/README.md) |
| [xnviewmp](../xnviewmp/build_xnviewmp.sh) |  |  | [README](../xnviewmp/README.md) |
| [zotero](../zotero/build_zotero.sh) |  |  | [README](../zotero/README.md) |

## 后续维护

新增、归档或调整当前 AppImage 项目时，在获批文档范围内同步维护对应行，保持与应用清单和目录排序一致。确认新的对应上游仓库或入口迁移时，核实实际代码后更新链接；仅修改某个应用时，只核实该应用及其别名，不重新扫描其他项目。GoldenDict 与 GoldenDict-ng、Chromium 与其衍生版等不同项目不得仅凭近似名称互相代填。

上游代码的原文、采用与未采用的具体理由继续放在对应应用的差异文档中，本页只提供入口，不复制另一套判断记录。
