# ipcheck AppImage

`ipcheck.AppImage` 是 [stormzhang/ipcheck](https://github.com/stormzhang/ipcheck)（PyPI 包名 `ai-ipcheck`）的 x86_64 命令行便携包。设计目标是随包内置独立 Python 3 运行时与全部第三方依赖，减少对宿主机 Python 或全局 `site-packages` 环境的依赖。

## 打包方式

现有 [Build AppImages 工作流](../.github/workflows/build.yml) 在 Ubuntu 24.04 runner 上构建。脚本统一以 `/usr/bin/python3` 识别版本并通过公共 APT 解包入口提取对应的 Python 3 运行时包，再显式指定 `/usr/bin/python3` 调用公共入口 `Common/build/install_pypi_package.sh` 将 `ai-ipcheck` 及其全部依赖安装到 `AppDir/usr/lib/ipcheck` 并读取版本号，随后由 `linuxdeploy` 对包内 Python 解释器与 `lib-dynload` 收集共享库，最后由官方 `appimagetool` 配合 Type 2 runtime 封装 `dist/ipcheck.AppImage`。

`AppRun` 设计上仅隔离 `PYTHONHOME`、`PYTHONPATH`、`PYTHONNOUSERSITE`、`PYTHONDONTWRITEBYTECODE`、`PATH`、`LD_LIBRARY_PATH` 与 `XDG_DATA_DIRS`，保留宿主机 `TZ`、`HOME` 与代理环境变量，以供 `ipcheck --full`、`ipcheck --local` 等命令读取宿主机诊断上下文。

- [构建入口](./build_ipcheck.sh)
- [模板差异与专属说明](./docs/template-deviations.md)
- [上游项目仓库](https://github.com/stormzhang/ipcheck)
- [PyPI 发行页](https://pypi.org/project/ai-ipcheck/)

## 实机验证

### 2026-12-11：用户实机验证通过

用户已确认 `ipcheck.AppImage` 实机验证通过。

| 实测项目 | 通过结果 |
| --- | --- |
| 独立 Python 运行时隔离 | 执行 `./ipcheck.AppImage --full` 与 `ipcheck --full` 顶部均显示 `Linux / Python 3.12.3`，确认使用包内独立 Python 3.12.3 运行时与依赖。 |
| 网络环境与出口诊断 | 在未启用和启用 TUN 全局代理两种状态下，均正常完成出口 IP、DNS、风险评分、时区一致性与 Claude 端点检测并输出完整诊断结果。 |
