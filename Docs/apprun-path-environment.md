# AppRun 路径型环境变量说明

这份文档说明 AppImage / linuxdeploy 中常见路径型环境变量的用途，以及仓库公共路径整理脚本的边界。目录不是越多越好；每个变量只应包含与自身用途匹配的目录。

| 变量 | 用途 | 常见 AppDir 目录 |
| --- | --- | --- |
| `PATH` | 查找可执行程序 | `usr/bin`、`usr/libexec`、`bin`、`opt/<应用>` 中真实入口所在目录 |
| `LD_LIBRARY_PATH` | 查找 ELF `.so` 动态库 | `usr/lib`、`usr/lib64`、multiarch lib、`opt/<应用>/lib` |
| `XDG_DATA_DIRS` | 查找共享数据、desktop、icons、schemas 等 | `usr/share`、`share`、`opt/<应用>/share` |
| `QT_PLUGIN_PATH` | Qt plugin 根目录 | `usr/plugins`、Qt 安装的 `plugins` 根目录、应用自带 Qt plugin 根目录 |
| `QT_QPA_PLATFORM_PLUGIN_PATH` | Qt 平台插件目录 | 实际 `platforms` 目录 |
| `QML_IMPORT_PATH` / `QML2_IMPORT_PATH` | QML import 根目录 | 实际 `qml` 目录 |
| `QT_TRANSLATIONS_PATH` | 当前项目需要时指定 Qt 翻译目录 | 实际 `translations` 目录 |
| `GI_TYPELIB_PATH` | GObject Introspection typelib | `girepository-1.0` |
| `GTK_PATH` | GTK 模块搜索路径 | 当前 GTK 主版本对应的模块目录 |

不要把 `etc`、`usr`、`usr/bin`、`usr/lib`、`usr/share` 无差别塞进所有变量。例如 `usr/share` 不属于 `LD_LIBRARY_PATH`，`usr/lib` 也不属于普通 `PATH`。

`GSETTINGS_SCHEMA_DIR`、`GIO_MODULE_DIR`、GTK immodules / pixbuf cache 等并不是上表这种可以统一扫描的通用路径列表。使用 linuxdeploy GTK plugin 时，这些值优先由 GTK hook 根据最终部署结果设置；不要在公共脚本里重新覆盖。

## 公共整理脚本

仓库公共脚本：

`Common/linuxdeploy/normalize_apprun_paths.sh`

这个脚本只用于确需校准、最终目录仍不确定且已获准使用的项目，调用位置是：**第二次 linuxdeploy 完成之后、最终 appimagetool 封装之前**。它不是所有首次打包或 Qt 项目的默认步骤。已经使用临时整理、成品路径尚未确认的项目应保留该调用，不能仅因构建成功、静态检查通过或整理结果看起来合理就提前删除。

脚本处理规则：

- 优先处理 `AppDir/AppRun.wrapped`；没有 wrapped 时才处理 `AppDir/AppRun`。
- 只整理当前应用已经声明的路径型 `export`，不会创建“万能 AppRun”，也不会给应用强行增加未声明的环境变量。
- 已声明且目录真实存在、用途匹配的 AppDir 路径保留；不存在或放错变量的路径删除；第二次 linuxdeploy 后实际生成的同用途标准目录会补入并去重。
- 保留应用现有路径顺序，再追加自动发现目录，避免无依据改变已有搜索优先级。
- 应用专用目录只有在能够从目录位置或实际内容确认用途时才保留；例如可执行目录进入 `PATH`、库目录进入 `LD_LIBRARY_PATH`、Qt plugin 根目录进入 `QT_PLUGIN_PATH`。无法安全归类的特殊路径仍由对应 AppRun 和 README 明确维护。
- 名为 `Plugins` 或 `plugins` 的目录不自动视为 Qt plugin 根目录；必须实际包含 `platforms`、`imageformats`、`platforminputcontexts` 等 Qt plugin 分类目录才进入 `QT_PLUGIN_PATH`。
- 只改路径型 `export` 行；不会改 `exec`、语言、主题、缩放、输入法、`QT_QPA_PLATFORM`、OpenGL 后端等应用专用逻辑，也不会覆盖 linuxdeploy 生成的顶层 hook `AppRun`。
- 如果同一个受管变量在目标 AppRun 中重复定义，脚本直接失败，不猜测应该修改哪一处。
- 写回后执行 `bash -n`；路径整理导致或暴露 Shell 语法错误时，当前构建立刻失败，不继续封装。
- `Common/` 下的公共脚本发生修改时，构建计划会扫描应用脚本，只选择直接或间接引用对应公共脚本的消费者重新构建。
- 用户确认成品路径后，应结合已有成品解包结果、完整入口文件、目录清单或清晰截图核对真实目录与路径型 export，把确认过的 export 原样固化回对应构建脚本的根 AppRun，并删除该项目的整理脚本调用；不能让已经确定的路径在每次构建中继续自动猜测。

因此公共脚本负责“根据最终 AppDir 校准路径”，而每个应用自己的 AppRun 仍负责决定“这个应用到底需要哪些变量和特殊设置”。

## 从临时整理转为稳定 AppRun

已经使用临时整理的项目，在成品路径确认前继续保留该调用。确认时使用已有的最终成品入口文件、解包目录清单或清晰截图，并按实际产物核对入口和各项 export：官方插件生成 hook 时核对顶层 `AppRun`、`AppRun.wrapped` 与 `apprun-hooks/` 的关系，没有 hook 时核对完整的顶层 `AppRun`。入口文件应包含完整 export，目录证据用于确认路径及用途；信息不足时不得补猜。AI 的取证方式继续遵守 AGENTS.md 的连接器限制，不要求用户在主机上执行新操作。路径存在只是第一步，还必须确认目录内容与变量用途一致：

- Qt plugin 根目录应包含 `platforms`、`imageformats`、`platforminputcontexts` 等分类目录；普通动态库目录或应用自己的 `Plugins` 目录不能仅凭名称加入 `QT_PLUGIN_PATH`。
- QML 路径必须是实际 import 根目录；不存在的 `usr/qml` 不得保留。
- 应用自己的语言目录如果由程序自行发现，或其内容已经链接、复制到 `usr/translations`，不必重复放入 `QT_TRANSLATIONS_PATH`。
- `AddOn`、`UI`、资源包和应用私有插件目录由应用自身使用，不属于 `PATH`、`LD_LIBRARY_PATH` 或 Qt 路径，除非文件内容和实际加载方式能够证明用途。

确认完成后，应把 `AppRun.wrapped`（无 wrapped 时为 `AppRun`）中已经核对的路径型 export 原样写进项目构建脚本生成的根 AppRun，并在同次修改中移除该项目对公共整理脚本的调用、同步应用 README。固化时一并保留目录顺序、引号和 `${变量:+:$变量}` 等继承变量的拼接方式，不能只抄目录名称。存在官方插件 hook 时，顶层 hook AppRun 仍由 linuxdeploy 生成，不得抄回构建脚本；没有 hook 时不得人工补造。后续不得仅因通用模板变化而重写已经确认有效的 AppRun。

## 保留 `opt/` 原始路径时的 Qt `qt.conf` 说明

`linuxdeploy-plugin-qt` 默认只在 `AppDir/usr/bin/qt.conf` 生成路径配置（`Prefix = ../`、`Plugins = plugins`）。当 Qt 主程序按规则留在 `AppDir/opt/<应用>/` 且同目录没有 `qt.conf` 时，即使 `AppRun` 已设置 `QT_PLUGIN_PATH`，`libQt*Core` 仍可能按编译内置前缀（如 `qt_prfxpath=/usr`）继续扫描宿主机 Qt 插件目录（如 `/usr/lib/x86_64-linux-gnu/qt6/plugins`）。在系统装有其他版本 Qt 的机器上，终端会出现 `qt.core.plugin.loader` 和 `Plugin uses incompatible Qt library` 提示；在系统装有同版本 Qt 的环境中，还可能误加载宿主插件。

- **先查官方是否自带 `qt.conf`**：官方 DEB、压缩包或现成 Qt AppImage 可能已在 `opt/<应用>/` 内自带 `qt.conf`（例如指向应用私有 Qt 的 `lib` / `plugins` 目录）。先读取原文件内容并核对包内插件位置，禁止盲目覆盖；原配置已指向包内有效目录时直接保留，只有它指向失效或宿主绝对路径时才按需调整。
- **按证据最小补充**：不搬迁 `opt/` 主程序，也不为所有应用提前统一写入。仅当运行日志出现扫描宿主 Qt 插件目录或插件版本冲突、且主程序同目录确实缺少 `qt.conf` 时，再经确认补充最小 `qt.conf`，用相对路径指向 `AppDir/usr`（例如 `opt/<应用>/qt.conf` 写入 `Prefix = ../../usr` 与 `Plugins = plugins`；目录更深时按实际层数调整 `../`），并且只填写包内实际存在的目录项。写入时可保留存在性判断，避免后续上游版本自带 `qt.conf` 时被静默覆盖。
- **解析依据**：按 Qt 官方 `qt.conf` 规则，Linux 下相对 `Prefix` 相对于可执行文件所在目录（`QCoreApplication::applicationDirPath()`）解析，`Plugins` 等条目相对于 `Prefix` 解析。

## 清理 AppImage 运行时变量（终端与子进程启动器类应用）

使用 `linuxdeploy` 或直接 `appimagetool` 手写 `AppRun` 时，Type 2 runtime 会自动向环境导出 `APPDIR`、`APPIMAGE`、`ARGV0`、`OWD`。与 `quick-sharun` 自带 `unset ARGV0` 不同，自定义 `AppRun` 若未主动清理，这些变量会直接透传给应用派生的子进程（`zsh` / `bash`、桌面子应用、嵌套 AppImage 等）。

- **已知故障**：在 `zsh` 中，`ARGV0` 是特殊参数——只要环境变量 `ARGV0` 非空，`zsh` 执行任意外部命令时都会把该进程的 `argv[0]` 覆盖为 `$ARGV0`（即外层 AppImage 路径）。在由 `systemctl` 提供 `poweroff`、`reboot`、`halt`、`shutdown` 兼容软链接的宿主机环境中，`argv[0]` 被篡改后会退化为无参 `systemctl`（直接打印 unit 列表而无法关机）。此外，透传 `APPDIR`、`APPIMAGE`、`OWD` 也可能干扰在终端或启动器内继续运行的其他 AppImage。
- **适用范围与前提**：适用于会派生用户 shell 或外部宿主程序的自定义 `AppRun`（终端模拟器如 Alacritty / Kitty、窗口管理器如 i3wm、应用启动器、带内置终端的编辑器/IDE 等），且须先确认主程序本身及内置更新功能（如自更新逻辑）在运行期不依赖 `APPDIR`、`APPIMAGE`、`ARGV0`、`OWD`。
- **标准做法**：
  - 单入口应用：在 `AppRun` 完成路径计算、即将 `exec` 主程序之前执行 `unset APPDIR APPIMAGE ARGV0 OWD`。
  - 需要按 `ARGV0` 分派多入口的应用（如 `kitty`/`kitten`、`i3wm` 套件）：先完成 `ARGV0` 读取与分支选择，再执行 `unset APPDIR APPIMAGE ARGV0 OWD`，且不要额外 `export APPDIR`。
