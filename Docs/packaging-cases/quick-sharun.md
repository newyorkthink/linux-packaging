# quick-sharun 说明

这里记录已经核对过的 quick-sharun 行为，避免以后再判错。

新的结论往下面追加，不要另开一篇，也不要改掉旧条目让它看起来从未错过。具体应用的脚本和验收记录不写在这里。

## 不会自动加更新 hook

quick-sharun 不会自动加入更新 hook。

只有构建脚本自己把 `self-updater.hook` 写进 `ADD_HOOKS`，才会加入。仓库标准写法里没有这行，也没有 `unset ADD_HOOKS`、`unset UPINFO`、`unset GITHUB_REPOSITORY`。

GitHub Actions 自带的仓库名不会让 quick-sharun 自动加上更新 hook。

错误判定：曾认为打包时会因为这个仓库名自动写上更新，所以脚本里要取消那三个变量。这个判定是错的。不要为此在脚本里加这三行。

## Qt 主题插件警告

quick-sharun 打入 Qt 后，主题插件没装就会警告。同一次打包里可以连续出现下面三段，正文相同，只有插件名不同：

```text
WARNING: Qt was deployed but there is no kvantum plugin!
This means the application will lack proper theme support!
Install the packages that provide theme support before deploying
In archlinux those are: qt6ct kvantum lxqt-qtplugin

WARNING: Qt was deployed but there is no qtlxqt plugin!
This means the application will lack proper theme support!
Install the packages that provide theme support before deploying
In archlinux those are: qt6ct kvantum lxqt-qtplugin

WARNING: Qt was deployed but there is no qt6ct plugin!
This means the application will lack proper theme support!
Install the packages that provide theme support before deploying
In archlinux those are: qt6ct kvantum lxqt-qtplugin
```

In archlinux those are 后面的三个包名是固定的，不表示三个都缺。实际缺少的是 there is no 后面的那个插件。

安装要求见 [Anylinux / quick-sharun 规范的 Qt 主题插件一节](../../anylinux_projects.md#qt-主题插件)。

## 默认缓存目录 AppImage-Cache

quick-sharun 封装时会自动生成 `AppDir/AppRun.sh` 和 `AppDir/AppRun.lib`。沿用默认 `AppRun.sh` 的 AppImage 在启动时会加载 `AppRun.lib`，将 `XDG_CACHE_HOME` 重定向到 `${XDG_CACHE_HOME:-~/.cache}/AppImage-Cache`（默认即 `~/.cache/AppImage-Cache`），并把宿主原缓存目录下的 `thumbnails` 软链接到 `AppImage-Cache/thumbnails` 以共享缩略图。

这是上游 `pkgforge-dev/Anylinux-AppImages` 在 `useful-tools/quick-sharun.sh` 中统一注入的默认行为，不是本仓库在单个应用构建脚本里写死的。上游这么做主要是避免 AppImage 内置 `fontconfig` 与宿主版本不一致、共用宿主缓存导致字体异常（见上游 issue #657）。

适用范围：使用 quick-sharun 且沿用默认 `AppRun.sh` / `AppRun.lib` 的 AppImage，只要程序或运行库遵守 `XDG_CACHE_HOME`，缓存都会共用这个目录；外部用同一工具打包的 AppImage 也会共用。

不会落入该目录的常见情况：

- 未使用 quick-sharun 的打包路线（如 `linuxdeploy`、直接 `appimagetool`、`electron-builder`、原样同步官方包以及 RunImage）。
- 自定义覆盖了 `AppRun.sh` 且未加载 `AppRun.lib`。
- 程序本身不读取 `XDG_CACHE_HOME`，而是直接写入固定目录（如 `~/.config` 或 `~/.cache` 下的固定子路径）。
- 启用了 AppImage 便携缓存模式（`XDG_CACHE_HOME` 已包含当前 `APPIMAGE` 路径），或启动时显式设置 `USE_HOST_XDG_CACHE_HOME=1`（关闭隔离后可能重新遇到与宿主 `fontconfig` 缓存冲突，默认保持上游行为即可）。

**注意桌面/窗口管理器父进程的连带透传**：若窗口管理器自身（如过去的 `i3wm`）曾用 `quick-sharun` 打包，在未拦截 `execl` 的旧版 `Anylinux-sharun`（如 `3.2.2`）下会把自身的 `XDG_CACHE_HOME=~/.cache/AppImage-Cache` 一起传给所有桌面子进程，使宿主原生程序以及 `linuxdeploy`、`appimagetool` 打包的 AppImage（原本应写入 `~/.cache`）也被强行塞进 `~/.cache/AppImage-Cache`；而上游升级运行时后又会导致整棵桌面子进程环境突变。因此诸如 `i3wm` 的桌面会话根进程**不得再使用 `quick-sharun` 打包**；在 `i3wm` 切换回 `linuxdeploy` 后，普通程序和 `linuxdeploy`/`appimagetool` AppImage 会正常写回 `~/.cache`，所有由 `quick-sharun` 打包的应用仍通过各自的 `AppRun.lib` 主动把缓存隔离到 `~/.cache/AppImage-Cache`。

## SquashFS 元数据 sidecar 与 .DirIcon 按需压缩

2026-11-28，上游 `pkgforge-dev/Anylinux-AppImages` 在 [提交 `b00d53f`](https://github.com/pkgforge-dev/Anylinux-AppImages/commit/b00d53f92c825818f3d86c77bad577d79acc17d2) 将 `SQUASHFS_METADATA_SIDECAR` 默认改为 `1`。配套的 Rust `appimagetool` 会在 DwarFS 主体之前写入一个固定 `131072` 字节（128 KiB）的 SquashFS 元数据 sidecar 槽位，打包 `AppDir/.DirIcon`、主 `.desktop` 文件和桩 `AppRun`（zstd 22 级压缩后零填充至固定大小，使后续 DwarFS 偏移量保持稳定）。

- **正面作用**：只支持 SquashFS 的桌面文件管理器与缩略图插件（例如 KDE Dolphin 等）可以直接读取该 sidecar 并显示 `.AppImage` 文件图标，不必等用户再解压或配置额外环境。
- **失败原因**：`quick-sharun` 会把外部或包内原始 `$ICON` 直接复制为 `AppDir/.DirIcon` 而不做缩放；部分 `<应用>` 自带高分辨率大 PNG 图标，使 sidecar 压缩后超过 `131072` 字节上限而中断封装。

本仓库继续保留上游开启的 sidecar 机制，并在公共工具层统一兜底，不在各个 `<应用>` 的 `build_*.sh`、固定模板或 `--base` 统一基础包里重复加入缩图步骤：

1. [公共 `.DirIcon` 压缩入口](../../Common/appimage/prepare_quick_sharun_diricon.sh) 仅在 `AppDir/.DirIcon` 解析后大于 `98304` 字节（96 KiB，为 `.desktop`、桩 `AppRun` 与文件系统头留出余量）时介入，依次尝试 `256x256>` `PNG32` 与 `256x256>` / `192x192>` / `128x128>` `PNG8` 原子替换 `.DirIcon`；原 `AppDir` 内的 `<图标>` 文件以及 `<= 98304` 字节的小图标、SVG 均保持原样不动。
2. [共享构建 Action](../../.github/actions/build-anylinux/action.yml) 在 `quick-sharun --make-appimage` 阶段通过包装入口统一检查并调用上述公共脚本；仅当实际命中超大 `.DirIcon` 且容器尚未提供 `magick` / `convert` 时，才调用 `Common/arch/install_packages.sh imagemagick` 按需补装，发生在依赖扫描完成之后，不污染包内运行库也不增加普通小图标项目的构建耗时。
3. 适用范围仅限 `quick-sharun` 路线；使用 `linuxdeploy` 或直接 Type 2 runtime `appimagetool` 的流程没有该 128 KiB sidecar 限制，继续走各自原有的 [图标兼容准备](../appimagetool-icon-compatibility.md)。若脱离共享 Action 在本地单独构建超大图标的 `<应用>`，需构建环境已安装 `imagemagick`。
