# Firefox 模板差异

Firefox 采用 [GTK 模板](../../Templates/quick-sharun/tauri-gtk-deb.sh) 的标准阶段和 quick-sharun 封装方式。生成器没有 Mozilla 官网归档来源和省略中文 locale 的参数，因此仅为本应用按已批准的专属流程直接编写[构建脚本](../build_firefox.sh)，未修改模板或生成器。

| 构建阶段 | 专属处理与依据 |
| --- | --- |
| [安装](../build_firefox.sh#L10-L13) | 安装 [Arch Firefox](https://archlinux.org/packages/extra/x86_64/firefox/) 准备依赖和桌面资源。基础包已含 IBus，Firefox 依赖 FFmpeg。另装 Fcitx5 GTK、libcanberra、Mesa 和 Vulkan 加载器，无需 DEB 解包工具。 |
| [下载和解包](../build_firefox.sh#L20-L27) | [公共入口](../../Common/download/download_json_checksum_asset.sh) 用正式版 JSON 和同版 SHA-256 清单取得 Mozilla 英文归档。清单条目含架构和语言子目录，不能只按文件名匹配。公共解包后保留整个程序目录。 |
| [图形依赖](../build_firefox.sh#L45-L50) | 在模板的 GTK 部署设置后，原样使用 [pkgforge-dev 的两项设置](https://github.com/pkgforge-dev/Firefox-AppImage/blob/3352850f58ae63418595f3a9e148f51a02af1aeb/make-appimage.sh#L34-L35)。 |
| [依赖收集](../build_firefox.sh#L55-L57) | 仅为本次扫描设置 `LD_LIBRARY_PATH`，使 Mozilla 的相邻库优先参与解析。在同一行中指定完整程序目录、音视频库和 GTK 3 的 IBus、Fcitx5 模块。 |
| [配置文件选择](../build_firefox.sh#L59-L60) | 收集依赖后、封装前，原样采用[上游第 44 行](https://github.com/pkgforge-dev/Firefox-AppImage/blob/3352850f58ae63418595f3a9e148f51a02af1aeb/make-appimage.sh#L44)，将 `MOZ_LEGACY_PROFILES=1` 追加到 `AppDir/.env`。运行时由 Firefox 选择默认配置文件，不指定个人目录。 |
| [语言和封装](../build_firefox.sh#L62-L66) | 英文原包不生成中文 locale，不写入 `LANG`、`LANGUAGE`、`LC_*`、`LOCPATH` 或输入法选择变量。沿用自动生成的 AppRun，不添加主题或启动参数。 |

其余上游专属处理均未启用，逐项依据见[上游取舍](./pkgforge-differences.md)。路径与参数见[固定配置](./hardcoded.md)，实测结果见[实机验证](../README.md#实机验证)。
