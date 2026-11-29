# GNU MAC Changer AppImage

`macchanger.AppImage` 是 GNU MAC Changer 的 x86_64 命令行便携包。AppRun 转发原版参数，桌面入口在终端显示帮助并使用 Kali 的网卡图标。

## 打包方式

现有 [Build AppImages 工作流](../.github/workflows/build.yml) 在 Ubuntu 24.04 runner 上构建。公共下载入口校验 Kali Rolling 的 APT 签名索引、`macchanger` amd64 DEB 的 SHA-256 和包身份。公共解包入口保留原布局，随后由 linuxdeploy 整理 AppDir，使用官方 appimagetool 和 Type 2 runtime 生成 `dist/macchanger.AppImage`。

两份厂商表放在包内，程序中的读取路径随包重定位。发行版 DEB 的网络事件钩子和日志轮转配置在 AppDir 中移除。完整的 APT 软件包版本写入 `dist/version.txt`。构建成功发布后，当前 Job 更新 `latest` Release 的 `macchanger` 版本条目。

- [构建入口](./build_macchanger.sh)
- [模板差异与固定配置](./docs/template-deviations.md)
- [Kali 软件包及源码入口](https://pkg.kali.org/pkg/macchanger)
- [上游 GNU MAC Changer](https://github.com/alobbs/macchanger)
- [Kali 图标原始 SVG](https://www.kali.org/tools/macchanger/images/macchanger-logo.svg)

## 核对状态

已从 `macchanger 1.7.0-6 amd64` DEB 静态核对主程序、两份厂商表和系统安装钩子，确认两条完整数据路径各出现一次。

## 实机验证

### 2026-11-29：用户实机验证通过

用户已确认 GNU MAC Changer AppImage 实机验证通过。

| 实测项目 | 通过结果 |
| --- | --- |
| 随机更换 MAC 地址 | 重新启用网卡后，查询到的当前 MAC 地址与随机生成的新地址一致，原厂 MAC 地址保持不变。 |
