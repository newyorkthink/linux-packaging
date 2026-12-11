# Claude Desktop 模板参数与差异

## 当前采用的基础模板

`build_claude-desktop.sh` 在已批准的 69 行基础上移除 10 行包内强制中文 locale 段，并补入 11 行标准协议登记，脚本共 70 行。[Electron 直接下载基础模板](../../anylinux_projects.md#直接下载安装包的标准模板)

## 安装、下载与解包参数

- 安装：`claude-desktop fcitx5-gtk dpkg`。先在构建系统安装应用与依赖，原有基础工具由 `--base` 覆盖。
- 下载：`Common/aur/download_deb_source.sh claude-desktop x86_64 claude-desktop.deb`，保持模板的三行调用。公共入口复用现有 AUR 解析与公共下载，不在应用脚本添加来源解析或校验代码。
- 解包和复制：公共解包入口提取到 `claude-desktop-unpacked`，完整复制其中 `usr/lib/claude-desktop/` 到 `AppDir/bin/`。程序文件不取自系统安装目录。

## 打包元数据与版本参数

- 应用名、主程序、窗口类、图标和 desktop 直接赋值，来源见 [固定配置说明](hardcoded.md)。
- 版本调用为 `read_app_version.sh pacman claude-desktop`，最终仍在成功生成 AppImage 后单行保存到 `dist/version.txt`。
- quick-sharun 输入为 `AppDir/bin/*`，未增加未经确认的辅助程序参数，也没有额外的 `NO_STRIP`、`STRACE_MODE` 或许可证复制段。

## 语言与 locale 偏差

本应用有意不套用基础模板中的包内中文 locale 生成与 `AppDir/.env` 语言覆写（`LANG=zh_CN.UTF-8`、`LANGUAGE=zh_CN:zh`、`LC_MESSAGES=zh_CN.UTF-8`、`LOCPATH`）。

- 原因：移除包内强制中文 locale 配置，避免覆盖用户原有的系统语言环境。
- 处理：删除该段配置，使 Claude Desktop 按运行环境选择语言；Fcitx5 GTK3 中文输入模块仍按依赖正常收集，不影响按需输入中文。

## 可选协议登记

在第一次 quick-sharun 后、最终封装前调用公共协议入口，生成 `AppDir/bin/20-claude-desktop-protocol.hook`。运行时把 `x-scheme-handler/claude` 指向用户级 `com.anthropic.Claude.desktop`，桌面入口通过 `%U` 将完整 URI 交给当前 AppImage。[构建脚本](../build_claude-desktop.sh#L55)

## 官方专属处理的状态

用户本次明确要求暂不采用 pkgforge-dev 的 QEMU / 固件部署、独立 NSPR hook、asar 修改及其他专属开关。相关代码只保存在 [pkgforge 差异记录](pkgforge-differences.md)，状态为“未启用”，不属于当前模板中已经生效的差异。

后续用户要求加入某项处理时，必须重新读取对应官方仓库的当前源码，确认它仍存在且适用，再取得本次加入的授权。固定 commit 的历史记录不能作为自动恢复依据。

## 验证记录

模板检查覆盖 69 行基础脚本的通用注释、空行、执行顺序及允许变化的参数位置。公共下载入口已在临时目录完成调用与失败处理检查。

邮件登录回跳结果见 [实机验证](../README.md#实机验证)。
