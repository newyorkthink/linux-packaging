# MailMaster Google 授权回跳排查记录

## 当前状态

2026-11-06：首次记录 MailMaster `5.0.2.1011` 在 Google 账号登录及权限页面确认授权后出现 `ERR_CONNECTION_REFUSED`，邮箱添加未完成。当时日志未记录最终失败回跳 URL，因此暂缓处理。

2026-12-02：在实机使用 CEF `--log-net-log` 取得脱敏回跳地址，并对照 `libmastercore.so` 反汇编定位到确切根因（Google 按 RFC 9207 将 `iss=https://accounts.google.com` 放在查询串首位，触发客户端硬编码前缀 `http://localhost/?code=` 漏匹配）。已新增最小符号重定向兼容层 `patches/oauth-callback.c` 与 `patches/prepare_oauth_callback.sh`；提交 `ce1cc42` 构建后的 `mailmaster.AppImage` 经实机复测已通过 Gmail 授权登录并正常同步收件箱。

本记录同时用于向后续维护者说明 `patches/prepare_oauth_callback.sh` 的存在依据：**除非确认上游新版本已不再硬编码 `http://localhost/?code=` 前缀匹配并通过 Gmail 实机授权验证，否则不得删除该兼容层。** 既有界面显示、中文输入和附件选择器的实机通过结论继续保留。

## 检查范围与已有证据

- 读取 [构建脚本](../build_mailmaster.sh)、[应用 README](../README.md)、既有兼容说明，以及 ChatGPT 的协议登记处理。
- 对照 [AUR 配方快照](https://github.com/archlinux/aur/tree/28daf15d8ff9c1efe75dbe2edd1e0673b3ffbe46)所列原始 DEB 与仓库已发布的 AppImage。原始 DEB 的 SHA-256 与配方一致。
- 核对现有授权页面截图、应用日志和浏览器日志。日志记录了 OAuth 窗口启动和 `redirect_uri=http://localhost`，没有找到最终失败地址、接收到授权码或换取令牌的记录。
- 对已有二进制中的回调识别分支做离线调用检查。该检查使用占位授权码和替代回调，不包含真实 Google 登录、授权或令牌交换。

产物对比结果：

| 检查对象 | 结果 |
| --- | --- |
| `libmastercore.so` | 原包与 AppImage 的 `.text`、`.rodata` 内容一致。 |
| `libcef.so`、Qt Core、Qt Widgets | 本次比较的 `.text`、`.rodata` 内容一致。 |
| `webui.zip` | 原包与 AppImage 内容一致。 |

以上比较说明所检查的代码段、只读数据和网页资源保持一致，不代表整个 ELF 文件逐字节一致，也不能单独排除运行环境、依赖加载或其他封装因素。

## 回调识别条件

原包和 AppImage 都包含截取 `http://localhost/?code=` 并提取授权码的处理。在 Gmail 的 localhost 回调模式和主框架回调条件下，离线调用得到相同结果：

| 回调地址形式 | 识别分支结果 |
| --- | --- |
| `http://localhost/?code=<占位授权码>&scope=<占位权限>` | 进入授权码处理分支。 |
| `http://localhost/?authuser=<占位值>&code=<占位授权码>` | 未进入授权码处理分支。 |
| `http://localhost/?state=<占位值>&code=<占位授权码>` | 未进入授权码处理分支。 |

表中尖括号内容仅为脱敏占位符，不是可执行的登录地址。

这些结果确认了现有实现对回调地址格式的限制；由于实际失败地址没有被现有日志记录，不能认定本次失败就是参数顺序变化导致，也不能把离线识别通过写成真实授权成功。

## 不能直接套用的处理

- ChatGPT 使用 `codex://connector/oauth_callback`，其协议登记由 [公共 scheme hook](../../Common/desktop/write_scheme_hook.sh)处理。大师本次请求使用 HTTP 地址，新增自定义协议登记不能替代其内部回调处理。
- 大师已有内部收码分支，不能仅因地址为 `http://localhost`，就认定必须另外启动 80 端口监听程序；也没有证据表明把回调地址作为 AppImage 启动参数传入就能交给该向导。
- 代理入口标为 mixed 时，不能仅按某个常见端口号认定 HTTP / SOCKS5 选错。界面检测失败也不足以证明代理客户端未运行，或证明检测实现本身已经损坏。
- `Could not bind NETLINK socket`、营销页缺失及推送消息解析异常，与本次授权回跳分别记录和判断。现有材料不足以认定它们造成了此次失败，也不足以断言上游推送协议已经更换。
- 不将“客户端版本旧”“肯定与 AppImage 无关”或“应用专用密码已验证可用”作为本次结论。

## 2026-12-02 根因实锤与兼容层处理

### 真实回跳证据与二进制定位

1. **实机网络日志脱敏结果**：在 Gmail 权限页点击“继续”后，Google 实际回跳地址格式为：
   ```text
   http://localhost/?iss=https://accounts.google.com&code=<已隐藏>&scope=...&authuser=0&prompt=consent
   ```
   Google 服务端已正常签发 `code=`，并非拒绝授权，只是按 RFC 9207 在查询串首位加入了 `iss=https://accounts.google.com`。
2. **`libmastercore.so` 回调处理逻辑**：
   - `OnBeforeBrowse`、`OnLoadError` 及授权码提取函数全部调用 `std::string::find("http://localhost/?code=", 0, 23)` 进行前缀匹配，提取函数并直接从偏移 `+23` 字节起截到 `&` 作为授权码。
   - 当查询串首位为 `iss=...&` 时，上述匹配全部落空，`OnBeforeBrowse` 未拦截跳转，CEF 直接尝试访问本机 `http://localhost:80`，最终在窗口中报 `ERR_CONNECTION_REFUSED`。
   - 核对调用链确认，`libmastercore.so` 将 CEF 的 UTF-16 URL 转为 UTF-8 `std::string` 时，经由 `libcef.so` 导出的无版本动态符号 `cef_string_utf16_to_utf8` 完成。

### 兼容层实现（`patches/oauth-callback.c`、`patches/prepare_oauth_callback.sh`）

- 构建时先核对 `libmastercore.so` 存在未定义导入 `cef_string_utf16_to_utf8`（若上游未来改名则跳过，不强行破坏程序），编译生成 `opt/mailmaster/lib/libmailmaster-oauth.so`（仅链接包内 `libcef.so`，且通过 version script 只导出 `mailmaster_cef_string_utf16_to_utf8`），并用 `patchelf --rename-dynamic-symbols` 与 `--add-needed` **仅重定向 `libmastercore.so` 自身对该符号的导入**。
- 运行时先调用原 `cef_string_utf16_to_utf8`；仅当输出字符串以 `http://localhost/?` 开头、不以 `http://localhost/?code=` 开头且查询串中包含非空 `&code=` 时，在原缓冲区内将 `code=<值>&` 原地移至 `?` 紧后方（总字节长度、`output->length` 与 `output->dtor` 均保持不变），规范为 `http://localhost/?code=<值>&iss=...&scope=...` 交回原逻辑；其余所有字符串零修改直通。
- 不设置全局 `LD_PRELOAD`，不修改 `libcef.so`，不启动本地 80 端口监听服务，也不修改 `libmastercore.so` 的机器指令。
- 实机复测状态：2026-12-02 已使用提交 `ce1cc42` 构建的 `mailmaster.AppImage`（`5.0.2.1011`）完成实机复测，Gmail 授权页点击“继续”后顺利完成回跳并正常同步收件箱（收到 Google 授权成功提醒邮件），未再出现 `ERR_CONNECTION_REFUSED`。
