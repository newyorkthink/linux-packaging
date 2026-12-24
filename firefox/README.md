# Firefox AppImage

## 用途与产物

本目录将 [Mozilla 官方 Firefox Stable](https://www.firefox.com/en-US/download/all/desktop-release/) 的 Linux x86_64 英文版（`en-US`）打包为 `firefox.AppImage`。只跟踪正式版，不构建 Beta、Developer Edition、ESR 或 Nightly。

## 技术栈与打包方式

Firefox 使用 Gecko 和 GTK 3。[构建脚本](./build_firefox.sh) 通过 [应用清单](../.github/appimage-apps.json) 接入 [统一工作流](../.github/workflows/build.yml) 的标准 Arch Linux 任务。

1. 在构建容器中安装 Arch 官方 `firefox` 及运行依赖，使用该包的桌面入口和图标。
2. 从 [Mozilla 版本清单](https://product-details.mozilla.org/1.0/firefox_versions.json) 读取 `LATEST_FIREFOX_VERSION`，按当版 `SHA256SUMS` 校验英文归档，解包后将完整的 `firefox/` 目录放入 `AppDir/bin/`。
3. 由 quick-sharun 收集图形、音视频和输入法依赖，生成 AppRun 并封装。封装成功后将本次校验的版本写入 `dist/version.txt`，版本清单使用 `firefox` 键。

现有 GTK 模板使用 GitHub DEB 并生成中文 locale。Firefox 改用 Mozilla 的 `tar.xz`，省略中文环境设置。沿用 pkgforge-dev 的 OpenGL 和 Vulkan 部署设置及默认配置文件选择方式，不启用其多渠道发布和自更新 hook。详见[模板差异](./docs/template-deviations.md)、[上游取舍](./docs/pkgforge-differences.md)和[固定配置](./docs/hardcoded.md)。

## 运行与兼容说明

在 Linux 终端进入文件所在目录后执行以下命令。

```bash
# 赋予 AppImage 执行权限。
chmod +x firefox.AppImage

# 启动 Firefox。
./firefox.AppImage
```

- 使用英文原包，保留 Firefox 内置主题和用户的语言偏好。打包脚本不设置语言或区域变量。
- 包内提供 IBus 和 Fcitx5 的 GTK 3 输入模块。输入法服务由宿主桌面会话提供，AppImage 不启动或切换输入法。
- AppImage 启用 `MOZ_LEGACY_PROFILES=1`，让 Firefox 按传统规则选择默认配置文件（Profile），避免仅因升级后挂载路径变化而新建 Profile。已有多个 Profile 时，默认选中的可能与此前使用的不同，数据不会自动合并。

考虑到部分网站的风控要求较严，本包有意保留 Firefox 的英文默认界面（`en-US`）。后续维护时，请将中文输入支持与界面语言分开处理，不要强制启用中文界面或中文语言环境。

## 实机验证

### 2026-12-24：用户实机验证通过

用户已确认 Firefox Stable `162.0.2` 实机验证通过。

| 实测项目 | 通过结果 |
| --- | --- |
| 启动与界面 | AppImage 正常启动，欢迎页和关于页面均显示英文（`en-US`）。 |
| 中文输入 | 地址栏可输入中文，候选词列表正常显示。 |

#### 运行观察

- 包内已包含 IBus 和 Fcitx5 的 GTK 3 输入模块，两者均已登记在输入模块缓存中。
- 本次运行的 AppImage 与原有 Firefox 使用各自的配置文件目录。

### 2026-12-24：用户实机验证通过

用户已确认 Firefox Stable `162.0.2` 实机验证通过。

| 实测项目 | 通过结果 |
| --- | --- |
| 配置文件复用 | 启用 `MOZ_LEGACY_PROFILES=1` 并仅保留原有 Profile 后，AppImage 重复启动时沿用该 Profile，没有新建配置文件。 |
| 界面与个性化设置 | 界面保持英文（`en-US`），原有书签栏、扩展图标和主题均正常显示。 |

#### 运行观察

- Firefox `162.0.2` 使用该 Profile 后，旧版 `161.0.1` 再次打开同一 Profile 时触发降级保护，提示 `Using an older version of Firefox can corrupt bookmarks and browsing history already saved to an existing Firefox profile.`，并提供 `Create New Profile` 和 `Quit` 两个选项。
