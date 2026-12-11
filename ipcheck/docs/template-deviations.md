# ipcheck LinuxDeploy 专属差异

[构建脚本](../build_ipcheck.sh)以 [linuxdeploy-cli-apt.sh](../../Templates/appimage/linuxdeploy-cli-apt.sh) 为底稿。模板默认从 APT 或固定归档获取单个原生可执行文件；`ipcheck` 为 PyPI 发布的 Python CLI（发行包名 `ai-ipcheck`），需要在包内同时携带独立 Python 3 运行时及全部第三方依赖。

| 位置 | 处理 | 依据 |
| --- | --- | --- |
| 准备构建环境 | 安装 `python3`、`python3-minimal`、`python3-pip` 和 `librsvg2-bin`。 | 分别提供包内 Python 运行时来源、PyPI 安装工具，以及 `prepare_appdir_for_appimagetool.sh` 转换自备 SVG 图标所需的 `rsvg-convert`。 |
| 下载并准备应用 | 参考 `gufw/build_gufw.sh` 统一以 `/usr/bin/python3` 识别版本并解包对应 APT 运行时包，再显式指定 `/usr/bin/python3` 调用 `Common/build/install_pypi_package.sh` 将 `ai-ipcheck` 及其全部依赖写入 `AppDir/usr/lib/ipcheck`，以该 PyPI 包元数据作为构建版本。 | 保证运行时与 PyPI 依赖的解释器版本及 ABI 一致，并遵守所有下载走 `Common/` 的仓库规则。 |
| 桌面入口与图标 | 上游 CLI 无图标与 desktop，将仓库自备 `resources/ipcheck.svg` 放入 `usr/share/icons/hicolor/scalable/apps/`，生成 `Terminal=true` 的 `ipcheck.desktop`。 | 满足 `linuxdeploy` 与官方 `appimagetool` 的图标及桌面入口校验，静态资源按规范放在 `resources/` 下。 |
| AppRun | 隔离 `PYTHONHOME`、`PYTHONPATH`、`PYTHONNOUSERSITE`、`PYTHONDONTWRITEBYTECODE`，通过 `exec "$HERE/usr/bin/python3" -m ipcheck "$@"` 启动，不覆盖宿主机 `TZ`、`HOME` 与代理变量。 | 上游支持 `python -m ipcheck`，同时避免硬编码脚本 shebang；保留宿主环境用于供网络与时区诊断读取，验证记录见 [实机验证](../README.md#实机验证)。 |
| 核心打包 | 向 `linuxdeploy` 传入 `--deploy-deps-only "$PY_APP"`、`--deploy-deps-only "$PY_DYNLOAD"` 与 `--desktop-file`。 | Python 入口为脚本，显式扫描解释器与 `lib-dynload` 扩展模块以收集 OpenSSL、libffi 等共享库。 |

工作区、工具链准备、初始 AppDir 和最终封装均沿用现有公共入口。
