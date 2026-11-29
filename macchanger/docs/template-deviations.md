# GNU MAC Changer LinuxDeploy 专属差异

[构建脚本](../build_macchanger.sh)以 [linuxdeploy-cli-apt.sh](../../Templates/appimage/linuxdeploy-cli-apt.sh) 为底稿。模板的 APT 模式用于构建环境内已安装的软件包，图标和桌面入口参数也不适用于该模式。此处从 Kali 签名仓库取得 DEB，并在解包后准备可独立运行的 CLI 资源。

| 位置 | 处理 | 依据 |
| --- | --- | --- |
| 下载并准备应用 | 调用公共签名 APT 入口，从 `https://http.kali.org/kali` 的 `kali-rolling/main` 查找当前 `macchanger:amd64`，以官方 keyring 验证索引。公共入口核对 DEB 的摘要、大小、包名、架构和版本后交给公共解包入口。 | [Kali 仓库说明](https://www.kali.org/docs/general-use/kali-apt-sources/) · [Kali 归档签名公钥](https://www.kali.org/blog/new-kali-archive-signing-key/) |
| 解包后 | 从 AppDir 移除 `etc/default/macchanger`、`etc/logrotate.d/macchanger`、`etc/macchanger/ifupdown.sh` 和 `etc/network` 下指向该脚本的两个钩子。 | DEB 的这些文件服务于发行版系统安装。默认配置中的 `ENABLE_ON_POST_UP_DOWN` 为 `false`。 |
| 厂商表路径与 AppRun | 检查 `/usr/share/macchanger/OUI.list` 和 `/usr/share/macchanger/wireless.list` 两条完整路径各匹配一次，再等长替换。AppRun 进入包内的 `usr/bin` 后执行原 CLI，使 `./../share/macchanger/` 指向包内数据。 | 上游在编译时通过 `LISTDIR` 设置路径。已从 `1.7.0-6 amd64` DEB 确认对应 ELF 中的两条路径各出现一次。 [编译路径定义](https://sources.debian.org/src/macchanger/1.7.0-6/src/Makefile.am) · [读取逻辑](https://sources.debian.org/src/macchanger/1.7.0-6/src/maclist.c) |
| 桌面入口和图标 | 将 Kali 的 SVG 作为图标源文件保留在包内 `usr/share/doc/macchanger/`，转换为同名 PNG，桌面入口设为 `Terminal=true`。保留 DEB 版权信息及其引用的 GPL 第三版许可正文。 | 原 DEB 包含 CLI 与数据。 [Kali 图标来源](https://www.kali.org/tools/macchanger/) |

工作区、依赖安装、工具链、初始 AppDir 和最终封装均调用现有公共入口。版本及验收状态见 [README](../README.md)。
