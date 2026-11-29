# AionUi AppImage

## 用途与产物

本目录从 AionUi 官网分发渠道获取 Linux x86_64 DEB，重新封装为 `aionui.AppImage`。

## 技术栈与打包方式

AionUi 使用 Electron 和包内的 AionCore 后端。构建时先安装预编译的 `electron37-bin`，满足 `aionui-bin` 的 `electron37` 依赖，避免在准备构建环境时从源码编译 Electron 和 Chromium；再通过 `--replace zlib-ng-compat` 提前替换基础容器中的 `zlib`，避免后续与 `aioncore-bin` 声明的 `zlib-ng-compat` 依赖发生非交互安装冲突。随后安装 `aionui-bin` 及所需依赖，再通过公共 Electron 更新清单入口独立获取官网 DEB。公共入口按同一份清单选择 amd64 资产并校验 SHA-512，解包前另核对 DEB 的架构。

构建保留官网 DEB 的完整程序目录、原生模块和 AionCore 后端。desktop 与图标来自本次下载的包，构建副本保留 `x-scheme-handler/aionui` 并在最终封装前通过 [公共协议入口](../Common/desktop/write_scheme_hook.sh) 生成 `20-aionui-protocol.hook` 注册 `aionui://` 登录回调，quick-sharun 收集 GTK3、图形和音频依赖。现有模板无法从 Electron 更新清单获取 DEB 和来源版本，因此按专用流程整理。处理依据见[模板差异](./docs/template-deviations.md)与[固定配置](./docs/hardcoded.md)。

## 版本元数据

版本取自校验本次 DEB 的同一份官网清单。AppImage 成功生成后，公共保存入口写入 `dist/version.txt`。workflow 按 `aionui` 接入统一版本清单。

## 运行

```bash
# 在下载目录启动 AionUi AppImage。
./aionui.AppImage
```

## 实机验证

### 2026-11-29：用户实机验证通过

用户已确认 AionUi `2.2.2` 实机验证通过。

| 实测项目 | 通过结果 |
| --- | --- |
| 启动与主界面 | 主界面正常启动并加载已有会话列表。 |
| 浏览器登录跳转 | 点击登录可正常调起系统浏览器完成登录并进入已登录状态，未再错调腾讯文档。 |
| 中文输入 | Fcitx5 中文候选条及输入框内简体中文输入正常。 |

#### 运行观察

- 浏览器完成登录后，本地一次性回调页 `127.0.0.1:45755/cb?...` 后续显示 `ERR_CONNECTION_REFUSED`，此时桌面客户端已完成登录并可正常使用。
