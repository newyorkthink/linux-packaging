# Firefox 与 pkgforge-dev 的打包差异

对照 [pkgforge-dev/Firefox-AppImage](https://github.com/pkgforge-dev/Firefox-AppImage/tree/3352850f58ae63418595f3a9e148f51a02af1aeb) 的 [README](https://github.com/pkgforge-dev/Firefox-AppImage/blob/3352850f58ae63418595f3a9e148f51a02af1aeb/README.md)、[依赖脚本](https://github.com/pkgforge-dev/Firefox-AppImage/blob/3352850f58ae63418595f3a9e148f51a02af1aeb/get-dependencies.sh)、[封装脚本](https://github.com/pkgforge-dev/Firefox-AppImage/blob/3352850f58ae63418595f3a9e148f51a02af1aeb/make-appimage.sh)和[工作流](https://github.com/pkgforge-dev/Firefox-AppImage/blob/3352850f58ae63418595f3a9e148f51a02af1aeb/.github/workflows/appimage.yml)。以下记录源码对照结果，实测结果见[实机验证](../README.md#实机验证)。

## 已采用

[上游封装脚本第 34 至 35 行](https://github.com/pkgforge-dev/Firefox-AppImage/blob/3352850f58ae63418595f3a9e148f51a02af1aeb/make-appimage.sh#L34-L35) 在收集依赖前启用两项图形部署设置。官方未说明原因。[本仓库构建脚本](../build_firefox.sh#L48-L50) 在相同阶段原样保留，用于收集 OpenGL 和 Vulkan 运行依赖。

```bash
# 复用官方代码：部署 OpenGL 和 Vulkan 运行依赖。
export DEPLOY_OPENGL=1
export DEPLOY_VULKAN=1
```

[上游封装脚本第 44 行](https://github.com/pkgforge-dev/Firefox-AppImage/blob/3352850f58ae63418595f3a9e148f51a02af1aeb/make-appimage.sh#L44) 在收集依赖后、封装前设置 `MOZ_LEGACY_PROFILES=1`。官方未说明原因。[本仓库构建脚本](../build_firefox.sh#L59-L60) 在相同阶段原样采用该命令。

```bash
# 复用官方代码：按传统规则选择默认配置文件，避免挂载路径变化影响选择。
echo 'MOZ_LEGACY_PROFILES=1' >>./AppDir/.env
```

[Firefox 的配置文件选择逻辑](https://github.com/mozilla-firefox/firefox/blob/FIREFOX_162_0_2_RELEASE/toolkit/profile/nsToolkitProfileService.cpp#L2387-L2400) 允许通过该变量关闭按安装目录分配专属配置文件的机制。由于 [AppImage 的挂载路径](https://github.com/VHSgunzo/uruntime/blob/v0.8.5/src/main.rs#L4966-L5004) 可能随镜像内容变化，本仓库采用传统的默认配置文件选择规则。该设置不迁移数据，也不强制与系统版共用特定目录。

## 按本仓库规范处理

- [来源与架构](https://github.com/pkgforge-dev/Firefox-AppImage/blob/3352850f58ae63418595f3a9e148f51a02af1aeb/get-dependencies.sh#L17-L46)使用 `product="firefox-latest-ssl"`、`farch=linux64` 和 `lang=en-US` 选择英文正式版，解包后执行 `mv -v ./firefox/* ./AppDir/bin`。本仓库使用 [Mozilla 正式版字段](https://product-details.mozilla.org/1.0/firefox_versions.json) 选择相同渠道，通过公共入口校验归档、解包和保存版本，完整复制程序目录。
- [依赖准备](https://github.com/pkgforge-dev/Firefox-AppImage/blob/3352850f58ae63418595f3a9e148f51a02af1aeb/get-dependencies.sh#L7-L13)使用 `get-debloated-pkgs --add-common --prefer-nano intel-media-driver-mini ffmpeg-mini`。上游称这些是精简包，未说明单独选择各包的原因。本仓库使用 Arch 官方包准备依赖，不替换构建环境中的图形和媒体库。
- [桌面资源](https://github.com/pkgforge-dev/Firefox-AppImage/blob/3352850f58ae63418595f3a9e148f51a02af1aeb/make-appimage.sh#L26-L33)通过 `ICON` 和 `DESKTOP` 指向远端 PNG 和 Arch desktop。官方未说明原因。本仓库直接取自已安装的 Arch 官方包，避免另外下载。

[上游依赖收集命令](https://github.com/pkgforge-dev/Firefox-AppImage/blob/3352850f58ae63418595f3a9e148f51a02af1aeb/make-appimage.sh#L38-L42)临时指定库搜索目录，并将音视频库列入扫描范围。官方未说明选择这些库的原因。

```bash
# 上游在扫描时优先查找程序目录中的库。
LD_LIBRARY_PATH=$PWD/AppDir/bin quick-sharun \
  ./AppDir/bin/* \
  /usr/lib/libavcodec.so* \
  /usr/lib/libcanberra.so*
```

[本仓库的扫描命令](../build_firefox.sh#L55-L57) 按模板保持单行，加入两套输入模块，未直接复用上面的多行命令。

```bash
# 本仓库兼容处理：仅在扫描时优先查找程序自带的库，同时指定两套 GTK 3 输入模块。
# 收集程序及其运行依赖。
LD_LIBRARY_PATH="$PWD/AppDir/bin" quick-sharun ./AppDir/bin/* /usr/lib/libavcodec.so* /usr/lib/libcanberra.so* /usr/lib/gtk-3.0/3.0.0/immodules/im-ibus.so /usr/lib/gtk-3.0/3.0.0/immodules/im-fcitx5.so
```

## 未启用

| 上游处理 | 原因与本仓库取舍 |
| --- | --- |
| [多渠道、多架构](https://github.com/pkgforge-dev/Firefox-AppImage/blob/3352850f58ae63418595f3a9e148f51a02af1aeb/.github/workflows/appimage.yml) 的 `channel: [stable, beta, devedition, esr]` 和 `arch: [x86_64, aarch64]` | 上游提供多种下载选择。本仓库仅发布 x86_64 Stable，无需为其他渠道执行 `rm -f ./dist/appinfo`。 |
| [自更新](https://github.com/pkgforge-dev/Firefox-AppImage/blob/3352850f58ae63418595f3a9e148f51a02af1aeb/make-appimage.sh#L7-L29) 的 `ADD_HOOKS="self-updater.hook"`、`UPINFO` | 上游 README 说明更新器会请求用户允许检查更新，脚本按渠道区分 zsync 文件。本仓库用统一发布入口，不添加自更新 hook。 |
| [运行时设置](https://github.com/pkgforge-dev/Firefox-AppImage/blob/3352850f58ae63418595f3a9e148f51a02af1aeb/make-appimage.sh#L36-L45) 的 `URUNTIME_PRELOAD=1` 和 `MOZ_APP_LAUNCHER=${APPIMAGE}` | 官方未说明原因。这两项分别用于[退出后保留挂载](https://github.com/pkgforge-dev/appimagetool/blob/0.7.2/src/config.rs#L115-L117)和[识别默认浏览器的启动路径](https://github.com/mozilla-firefox/firefox/blob/FIREFOX_162_0_2_RELEASE/browser/components/shell/nsGNOMEShellService.cpp#L102-L123)，均不参与配置文件选择。 |
| [封装后测试](https://github.com/pkgforge-dev/Firefox-AppImage/blob/3352850f58ae63418595f3a9e148f51a02af1aeb/make-appimage.sh#L55-L57) 的 `quick-sharun --simple-test ./dist/*.AppImage` | 上游用于短时启动检查。本仓库不把测试命令写入正式构建脚本。 |
