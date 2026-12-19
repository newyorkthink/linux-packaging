# Antigravity 固定配置依据

核对日期：2026-10-30。当前脚本面向仓库的 Linux x86_64 构建；不因设置 `ARCH` 而支持下载其他架构。

| 固定项 | 当前值 | 依据与用途 |
| --- | --- | --- |
| 系统包 | `antigravity` | [AUR PKGBUILD](https://github.com/archlinux/aur/blob/antigravity/PKGBUILD)；先安装应用及声明的依赖。 |
| 下载页 | `https://antigravity.google/download` | [官方打包下载代码](https://github.com/pkgforge-dev/Antigravity-AppImage/blob/0aebfce24807ec0b6c2388305e604da5102ea4f8/get-dependencies.sh)；动态取得当前链接，不固定版本。 |
| URL 范围 | `storage.googleapis.com/antigravity-public/antigravity-hub/<版本>-<构建号>/linux-x64/Antigravity.tar.gz` | 与已核实的官方页面链接格式及原脚本来源对应；公共入口要求唯一匹配，版本取同一 URL。 |
| 归档、解包、版本临时文件 | `antigravity.tar.gz`、`antigravity-unpacked`、`antigravity.version` | 本应用目录内的构建中间文件。 |
| 归档根目录 | `Antigravity-*` | [AUR 解包与安装代码](https://github.com/archlinux/aur/blob/antigravity/PKGBUILD)；完整保留程序目录。 |
| 应用名、程序名、窗口类 | `Antigravity`、`antigravity-app`、`Antigravity` | 应用名和窗口类沿用[系统主 desktop](https://github.com/archlinux/aur/blob/antigravity/antigravity.desktop)。`MAIN_BIN` 取自官网归档中的实际文件名，见[构建日志与入口说明](#主程序入口)。 |
| 图标 | `/usr/share/pixmaps/antigravity.png` | AUR PKGBUILD 的图标安装路径，直接读取已安装文件。 |
| 主 desktop | `/usr/share/applications/antigravity-app.desktop` | `DESKTOP` 采用 AUR 安装后的文件名，详见[桌面文件路径](#桌面文件路径)。 |
| 输出 | `dist/antigravity.AppImage`、`dist/version.txt` | 当前应用的固定产物名；封装成功后保存本次下载版本。 |
| 部署开关 | `DEPLOY_GTK=1`、`DEPLOY_OPENGL=1`、`DEPLOY_VULKAN=1` | GTK 使用标准模板；GL/Vulkan 原样保留官方与原构建已有的部署范围。 |
| 动态依赖 | `libnss_nis.so*`、`libnsl.so*`、`libnss_mdns*_minimal.so*`、`/usr/bin/bwrap` | [官方收集命令](https://github.com/pkgforge-dev/Antigravity-AppImage/blob/0aebfce24807ec0b6c2388305e604da5102ea4f8/make-appimage.sh)；处理不能仅依靠静态链接关系收集的模块与沙箱辅助程序。 |
| 中文环境 | `LANG=zh_CN.UTF-8`、`LANGUAGE=zh_CN:zh`、`LC_MESSAGES=zh_CN.UTF-8`、`LOCPATH=${SHARUN_DIR}/lib/locale` | 标准模板生成包内中文 locale 并在运行时定位。 |

没有设置强制 `DEPLOY_LOCALE`、`ADD_HOOKS` 或 `UPINFO`。这些未采用项的依据见 [官方处理判断](pkgforge-differences.md)。

## 主程序入口

2026-12-18 的 [Build Antigravity 日志](https://github.com/newyorkthink/linux-packaging/actions/runs/50216910496/job/154889216852)显示，构建环境安装了 AUR `2.41.1-1`，实际打包的是官网下载的 Linux x64 `2.42.0`。系统桌面文件的 `Exec=/usr/bin/antigravity %U` 指向系统命令。官网归档解包后，quick-sharun 扫描到的文件是 `./AppDir/bin/antigravity-app`。

首次收集依赖时，旧设置 `MAIN_BIN=antigravity` 未通过[主程序检查](https://github.com/pkgforge-dev/Anylinux-AppImages/blob/fe3fd90c8199206bec3e83ab154928835cb56930/useful-tools/quick-sharun.sh#L4740-L4772)。改为 `MAIN_BIN=antigravity-app`，让检查和 [AppRun 默认启动路径](https://github.com/pkgforge-dev/Anylinux-AppImages/blob/fe3fd90c8199206bec3e83ab154928835cb56930/useful-tools/quick-sharun.sh#L4406-L4416) 使用同一文件。下方两条 `head` 提示出自[脚本扫描循环](https://github.com/pkgforge-dev/Anylinux-AppImages/blob/fe3fd90c8199206bec3e83ab154928835cb56930/useful-tools/quick-sharun.sh#L2322-L2328)，遇到目录后继续扫描。退出码 1 来自主程序检查。

```text
'./AppDir/bin/antigravity-app' -> '/__w/linux-packaging/linux-packaging/antigravity/AppDir/shared/bin/antigravity-app'
'./AppDir/bin/chrome_crashpad_handler' -> '/__w/linux-packaging/linux-packaging/antigravity/AppDir/shared/bin/chrome_crashpad_handler'
'./AppDir/bin/chrome-sandbox' -> '/__w/linux-packaging/linux-packaging/antigravity/AppDir/shared/bin/chrome-sandbox'
 Generating lib.path...
Write lib.path: /__w/linux-packaging/linux-packaging/antigravity/AppDir/lib/lib.path
head: error reading '/__w/linux-packaging/linux-packaging/antigravity/AppDir/bin/locales': Is a directory
head: error reading '/__w/linux-packaging/linux-packaging/antigravity/AppDir/bin/resources': Is a directory

 ------------------------------------------------------------

 Main binary is set to 'antigravity', but this file is NOT present
 This is the default binary to be launched in this application
 Please make sure to bundle antigravity
 By default the main binary is taken from the top level desktop
 entry in '/__w/linux-packaging/linux-packaging/antigravity/AppDir', make sure to add the correct desktop entry
##[error]Process completed with exit code 1.
```

## 桌面文件路径

2026-12-19 的 [Build Antigravity 日志](https://github.com/newyorkthink/linux-packaging/actions/runs/50445616967/job/155664597782)显示，AUR `antigravity 2.42.0-1` 安装成功，官网归档也已下载完成。[quick-sharun 读取桌面文件](https://github.com/pkgforge-dev/Anylinux-AppImages/blob/e32263b9be87f3d888f7d25ebe43f0563f9f1bad/useful-tools/quick-sharun.sh#L3933-L3942)时找不到旧路径，随即退出。

```text
 /usr/share/applications/antigravity.desktop is NOT a valid path!
##[error]Process completed with exit code 1.
```

[AUR 的安装命令](https://github.com/archlinux/aur/blob/e4a49cddea3d19a8124498acad797c285e469ba4/PKGBUILD#L48-L56)保留了源文件名 `antigravity.desktop`，将它安装为 `antigravity-app.desktop`。

```bash
install -Dm644 $pkgname.desktop "$pkgdir/usr/share/applications/antigravity-app.desktop"
```

构建脚本将 `DESKTOP` 设为 `/usr/share/applications/antigravity-app.desktop`，供 quick-sharun 复制到 AppDir。图标仍为 `/usr/share/pixmaps/antigravity.png`。
