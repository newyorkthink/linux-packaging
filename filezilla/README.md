# FileZilla AppImage

## 用途与产物

本目录在 Ubuntu 24.04 原生构建环境中通过 `linuxdeploy`（GTK3 插件）和官方 `appimagetool`（Type 2 runtime）封装 FileZilla，产物为 `dist/filezilla.AppImage`。

## 打包方式

- 以 [GTK Ubuntu 仓库模板](../Templates/appimage/linuxdeploy-gtk-apt.sh) 为底稿，通过 `Common/apt/install_packages.sh` 安装 `filezilla`、`filezilla-common` 及 GTK3 / 输入法构建依赖。
- 通过 `Common/apt/extract_installed_package.sh` 按已安装版本下载并解包 `filezilla` 与 `filezilla-common`，随包保留主程序、`fzsftp`、`fzputtygen`、私有运行库、界面资源与 `zh_CN` 翻译。
- 通过 `Common/apt/download_and_extract_packages.sh` 解包 Adwaita 图标与 GTK 主题资源，并通过 `Common/linuxdeploy/prepare_locale.sh` 生成包内 `zh_CN.UTF-8` locale。
- 第二次 `linuxdeploy` 启用 GTK3 插件，同时用 `--deploy-deps-only` 收集 `fzsftp` 与 `fzputtygen` 的共享库依赖；最终由 `Common/linuxdeploy/package_appimage.sh` 封装并写入 `dist/version.txt`。
- 已检索 `pkgforge-dev` 组织，未找到对应 FileZilla 正式打包仓库，仅存在上游请求 Issue，因此按本仓库 Ubuntu 24.04 `linuxdeploy` 规范直接维护。

相关说明：

- [模板差异](./docs/template-deviations.md)
- [固定配置](./docs/hardcoded.md)
- [打包分类](../Docs/packaging-classification.md#linuxdeploy)

## 运行

下载 Release 中的 `filezilla.AppImage` 后赋予执行权限并直接运行：

```bash
chmod +x ./filezilla.AppImage
./filezilla.AppImage
```

## 版本元数据

`Common/apt/extract_installed_package.sh` 读取 Ubuntu 24.04 实际安装的 `filezilla` 版本并去掉 epoch 与 Debian 修订号作为上游版本；`Common/linuxdeploy/package_appimage.sh` 在封装成功后写入 `dist/version.txt`，由 `.github/workflows/build.yml` 的 `Build FileZilla` Job 发布资产并更新 `latest` Release 的 `software_versions.json`。

## 核对与状态

- 2026-12-02：首次新增 `filezilla` 的 Ubuntu 24.04 `linuxdeploy` 构建脚本、文档与工作流接入。已完成脚本静态核对、参数路径、公共入口调用与全仓 Git 文件模式检查；GitHub Actions 构建与实机运行待提交后验证。
