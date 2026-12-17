# 固定配置

| 项目 | 值 | 依据 |
| --- | --- | --- |
| 构建基线 | Ubuntu 24.04，glibc 2.39 | 原包运行时要求宿主缺少的 `GLIBC_2.43`，原始错误见 [README 修复记录](../README.md#glibc-运行库兼容性)。Python、GTK 和原生依赖只来自该构建环境 |
| 应用来源 | `https://archive.ubuntu.com/ubuntu`、`resolute`、`universe`、`gufw`，DEB 架构 `all`、索引架构 `amd64` | [官方当前包](https://packages.ubuntu.com/resolute/gufw) 无 WebKit 依赖；Noble 旧包仍需要 WebKit，故只下载并解包当前应用包，不安装跨发行版的原生库。版本和 DEB 地址取自签名索引，不固定版本 |
| 官方归档公钥 | `https://archive.ubuntu.com/ubuntu/project/ubuntu-archive-keyring.gpg` | [官方归档目录](https://archive.ubuntu.com/ubuntu/project/) 提供；公共入口验证 `InRelease`、索引与 DEB 摘要及包身份 |
| GTK | `DEPLOY_GTK_VERSION=3` | 上游 `gi.require_version('Gtk', '3.0')` |
| 主 desktop | `AppDir/usr/share/applications/gufw.desktop` | Gufw 上游 desktop 的 `Exec=gufw`、`Icon=gufw`，第二次 linuxdeploy 显式选择此入口，依据见[故障记录](./error.md) |
| 防火墙命令 | `/usr/sbin/ufw` | 上游 `UFW_PATH`。AppRun 只检查这个路径 |
| 宿主命令 PATH | `/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin` | `ufw_backend.py` 补丁使用这份路径，避免删除规则和启停时走包内 Python |
| 提权程序 | `/usr/bin/env` | 由 pkexec 或 sudo 提权后，通过该宿主命令恢复运行环境，再启动包内 Python |
| 配置文件对话框起始目录 | 按启动用户 UID 动态查询主目录，不写死个人路径 | 通过 `PKEXEC_UID`、`SUDO_UID` 及当前运行账号查询；不存在时回退到下一候选目录，最后使用 `/`，避免继承包内预设规则的工作目录。原始现象与处理见 [README 修复记录](../README.md#配置文件导入与导出默认目录) |
| 运行副本 | `/tmp/gufw-runtime.*` | 普通文件系统，供 root 执行；`/tmp` 禁止执行时会失败 |
| Python 包名 | 由当前解释器版本组成；共享 `libpython` 仅在 `ldd` 实际找到时追加 | 不写死 `3.14`，也不把缺少共享库当成错误。[Noble 当前解释器](https://packages.ubuntu.com/noble/python3-minimal) 为 Python 3.12，应用脚本仍从实际解释器动态读取系列号 |
| GTK 包名 | `libgtk-3-0t64` | [Ubuntu Noble](https://packages.ubuntu.com/noble/libgtk-3-0t64) 使用该包名，与本次原生运行库基线一致 |
| GTK 插件变量 | 不写死目录 | `GTK_EXE_PREFIX`、`GTK_PATH`、`GTK_IM_MODULE_FILE` 取插件产物并改到当前根目录。输入法缓存必须是副本内的文件 |
| 界面语言 | `LANG=zh_CN.UTF-8`、`LANGUAGE=zh_CN:zh`、`LC_ALL=zh_CN.UTF-8` | 软件包自带 `zh_CN` 翻译；先准备包内 `LOCPATH`，再通过 `env` 为界面子进程传入中文配置，避免调用方覆盖。启动 Shell 沿用宿主 locale，不提前触发中文 locale 加载。原始 locale 警告及复现结果见 [README 修复记录](../README.md#中文-locale深色主题窗口图标与-x11-输入) |
| 主界面主题 | `GTK_THEME=Adwaita:dark` | 按已选择的深色界面覆盖插件亮色回退；隔离 GTK 界面测试通过，Polkit 对话框仍由宿主控制；普通规则与日志使用主题前景色，保留原有状态色 |
| X11 root 输入 | 已有 Fcitx／IBus XIM 会话时 `GTK_IM_MODULE=xim` | 保留宿主 `XMODIFIERS`，通过 XIM 输入；原生 Wayland 与未配置 XIM 的会话不强制修改模块 |
| 窗口图标 | `icon_name=gufw` | 三个 UI 文件原本写死宿主 PNG 路径并报缺图；改从包内 hicolor 图标资源查找 |
| 库目录 | 同时加入 `usr/lib` 和 `usr/lib/x86_64-linux-gnu` | 只针对本次 x86_64 构建 |

用户已实测正式产物的图形授权与主窗口启动；本次中文菜单、深色主题、窗口图标及输入模块配置通过隔离 GTK 测试。用户后续实测已确认图形授权后的深色界面、中文菜单与 X11 中文输入正常。

用户实机验证通过，结果见 [README 实机验证](../README.md#实机验证)。

## Python 预编译

### 目录和参数

本次测试的 Gufw AppImage 随附 Python 3.12.3，解包后未发现 `.pyc`。[启动脚本](../AppRun)设置了 `PYTHONDONTWRITEBYTECODE=1`，普通用户每次启动都会创建新的临时副本。GTK 加载检查和界面程序各启动一次 Python，两个进程都可以读取随包提供的字节码。

[构建脚本](../build_gufw.sh#L138-L139)在第二次 linuxdeploy 完成后、最终封装前执行以下命令。

```bash
# 本程序专属处理：预编译 Python 标准库、GI 依赖和 Gufw 模块，供启动检查和界面进程复用。
"$PY_BIN" -I -m compileall -q -f --invalidation-mode checked-hash -s "$APPDIR" -p / -e "$APPDIR" "$APPDIR/usr/lib/python${PY_SERIES}" "$APPDIR/usr/lib/python3/dist-packages" "$APPDIR/usr/share/gufw/gufw/gufw"
```

- `PY_BIN` 和 `PY_SERIES` 沿用构建脚本识别的解释器和版本系列。标准库来自相应的 `pythonX.Y` 目录，PyGObject 等依赖位于 `python3/dist-packages`。
- 入口 `usr/share/gufw/gufw/gufw.py` 直接由 Python 执行。[直接执行的脚本不会读取同名缓存](https://docs.python.org/3/tutorial/modules.html#compiled-python-files)，因此只预编译它导入的同级 `gufw/` 包。
- [`compileall`](https://docs.python.org/3/library/compileall.html) 将缓存写入源码旁的 `__pycache__`，复制到随机目录后仍可使用。`-s` 和 `-p` 将字节码中的构建目录前缀替换为 `/`。`-e` 跳过指向 AppDir 外部的软链接，避免引入构建机的 `/etc/pythonX.Y/sitecustomize.py`。
- [`checked-hash`](https://docs.python.org/3/library/py_compile.html#py_compile.PycInvalidationMode.CHECKED_HASH) 让解释器加载缓存时核对源码哈希。保留源码和原有的运行时禁写设置。

### 隔离计时

在断网的 Bubblewrap 环境中使用解包目录内的解释器和依赖，三个方案各预热一次，再按全部六种排列交替测量，每组共六次。每轮在内存文件系统内复制到新目录，执行与启动脚本相同的权限调整，分别用两个独立进程检查 GTK 和导入 Gufw 模块。计时进程跳过 `Gdk.init([])`，未创建窗口、请求授权或调用宿主防火墙。

| 预编译范围 | 复制和权限设置 | GTK 检查 | Gufw 模块导入 | 三阶段合计 |
| --- | ---: | ---: | ---: | ---: |
| 无 | 72.75 ms | 164.31 ms | 223.90 ms | 460.11 ms |
| 仅 Gufw | 75.00 ms | 167.00 ms | 214.50 ms | 452.44 ms |
| 标准库、GI 依赖和 Gufw | 83.18 ms | 57.33 ms | 66.85 ms | 209.76 ms |

各列均独立取中位数。合计按每轮的总耗时计算，未计入退出时的清理、AppImage 挂载和解压、用户授权或主窗口绘制。第三组新增的 610 个字节码文件合计约 10.95 MiB，实际发布包的压缩体积增量未测量。

复制后，加载器实际读取了标准库、GI 依赖和 Gufw 的字节码。另对 609 个常规源码文件逐一核对了缓存头、源码哈希和记录的路径。标准库还有一个指向包内文件的源码软链接。

<details>
<summary>隔离计时与字节码检查输出</summary>

```text
Python 3.12.3 /source/usr/bin/python3 unprivileged True
plain pyc 0 extra_bytes 0
app pyc 14 extra_bytes 193143
full pyc 610 extra_bytes 11477353
observed bytecode loading after copy: stdlib 41 gi 21 app 14
ms: copy+chmod, GTK check, Gufw imports, combined, cleanup
plain median [72.75, 164.31, 223.9, 460.11, 17.36] combined trials [444.23, 538.91, 454.59, 476.09, 453.41, 465.62]
app median [75.0, 167.0, 214.5, 452.44, 18.26] combined trials [445.22, 447.11, 470.84, 457.76, 489.89, 430.09]
full median [83.18, 57.33, 66.85, 209.76, 19.74] combined trials [224.29, 199.64, 215.07, 210.69, 197.86, 208.83]
/usr/bin/bash: warning: setlocale: LC_ALL: cannot change locale (C.UTF-8): No such file or directory
usr/lib/python3.12 568
usr/lib/python3/dist-packages 27
usr/share/gufw/gufw/gufw 14
checked source hashes and filenames 609 external sitecustomize skipped
```

最后一次路径核对时，隔离环境中的 Bash 提示缺少 `C.UTF-8`。该次核对正常结束，计时使用包内的中文 locale。

</details>
