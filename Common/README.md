# Common

应用构建脚本只单行调用这里的公共入口。某个软件的修复记录不要写到这里，写回该软件目录。

## 公共代码与公共函数

- `Common/` 当前包含 `apt/`、`archive/`、`aur/`、`build/`、`config/`、`desktop/`、`download/`、`github/`、`gui/`、`linuxdeploy/`、`snap/` 等目录。本项只是标记为**需要后续重新完整审计**，不是认定这些公共实现当前一定有错误。
- 后续 AI 需要从调用方和公共实现两端一起检查，不能只看某一个 helper：确认职责边界是否正确、是否存在重复通用逻辑、参数语义是否一致、错误处理与返回码是否可靠、下载 / 校验 / DEB 元数据 / 解包 / linuxdeploy 初始化与最终封装是否由正确层负责。
- 重点检查近期从 PeaZip 等项目下沉到公共函数的逻辑，确认没有把应用专用规则错误公共化，也没有让应用脚本重复做公共入口已经负责的检查。
- 已经由用户明确确认有效的命令、调用顺序、AppRun 行为和打包基线必须逐字保留；公共化不能成为顺手重写这些稳定内容的理由。
- 必须同时检查所有受影响调用方，避免只修公共函数后才逐个发现调用参数、路径、返回值或行为不兼容。
- `archive/check_deb_metadata.sh <DEB 文件> <预期版本或空字符串> <预期包名或空字符串> <预期架构或空字符串>` 独立核对本地 DEB 的 `Version`、`Package`、`Architecture`，成功时无 stdout 输出；空的预期值跳过对应字段，至少指定一项。JSON、签名 APT、GitHub 资产和 HTML DEB 安装入口内部复用它，原参数、版本返回和各自校验范围保持不变。完整使用边界见下文。
- `archive/extract_archive.sh` 统一支持 DEB、Snap、包含 `.tar.zst` 在内的 tar 系列归档、Brotli 压缩的 `.distro` tar 包、ZIP 和 NSIS 安装包；应用脚本只传入归档文件与输出目录，应用专用的文件定位和目录调整仍留在应用脚本。ZIP 由 `unzip` 解包，`.exe` 安装包由 `7z` 提取内容，不执行安装程序；调用方提前提供所需工具，原有格式及两个参数的接口保持不变。
- `archive/extract_appimage.sh <官方 AppImage> <目标目录>` 校验传入文件存在且目标目录不为空或根目录；对只读保存的 Type 2 AppImage 赋权 `0755` 后进入目标目录执行 `--appimage-extract` 解包至 `<目标目录>/squashfs-root`，并核验 `squashfs-root/AppRun` 存在且可执行，不负责清理目标目录或安装依赖。
- `apt/extract_installed_package.sh <主软件包名> <AppDir> [附加软件包名 ...]` 先读取各包的已安装版本，再逐包下载同一版本并按原布局解包；成功后仅向 stdout 返回主软件包去掉 epoch / revision 的版本号。安装由调用方提前完成，本入口不重新安装软件。原有两个参数的调用保持兼容。需要保留完整 Debian 版本的既有项目，继续使用已确认的完整版本读取和 `apt/download_and_extract_packages.sh <AppDir> <包名=完整版本>` 调用，并在应用差异中说明；本入口的版本裁剪规则不变。
- `source linuxdeploy/prepare_build_workspace.sh <构建根目录> <产物名>` 在当前 Shell 中进入构建根目录，设置公共路径，并重建当前项目的 `source`、`AppDir` 和 `dist`。后续独立 helper 或子 Shell 的目录变化不影响调用方，不再重复切换到同一目录。显式追加 `--temporary-source` 时使用独立临时源目录，退出时清理；构建根目录下只重建 `AppDir` 和 `dist`，保留已有 `source`，该模式由公共入口设置 EXIT trap。原两参数模式继续使用构建根目录下的 `source`。
- `linuxdeploy/prepare_linuxdeploy_tools.sh` 独立执行时接收工具目录和可选的插件参数；通过 `source` 调用时依次接收工具目录、插件参数、中间 AppImage 路径和 runtime 路径，下载成功后通过同目录 `linuxdeploy/configure_environment.sh` 导出通用环境（`ARCH=x86_64`、`APPIMAGE_EXTRACT_AND_RUN=1`、`PATH`、`LDAI_NO_APPSTREAM=1`、`LDAI_OUTPUT` 与 `LDAI_RUNTIME_FILE`）。插件参数支持空字符串、`gtk`、`qt`、`gstreamer`、`gtk,gstreamer` 和 `qt,gstreamer`。GTK / GStreamer 脚本从官方默认分支动态取得并核对 Git blob SHA，Qt 插件继续使用官方 continuous Release。该入口只准备工具，linuxdeploy 的 `--plugin` 参数决定实际启用哪些插件。 直接 appimagetool 封装使用独立执行的 `--appimagetool <appimagetool 输出路径> <runtime 输出路径>`，一次完成两项官方下载、SHA-256 校验和执行权限设置，不下载 linuxdeploy 或插件；原有独立执行和四参数 source 调用保持不变。 直接封装可额外传入 `--release-ref latest`，从两个工具仓库各自的 `/releases/latest` 获取资产，校验摘要后只给 appimagetool 设置执行权限。未传此选项时直接封装继续读取 `continuous`。 下载工具时将官方直链、同一资产 ID 与 SHA-256 交给公共 GitHub 下载函数，直链失败后走认证回退。元数据未齐全时仍可重新查询原 Release，下载回退失败即结束。
- `linuxdeploy/initialize_appdir.sh <AppDir> [linuxdeploy 路径]` 切换到 `<AppDir>` 上级目录，在临时放行返回码的前提下设置 `APPIMAGE_EXTRACT_AND_RUN=1` 与 `ARCH=x86_64` 并执行 `"$LINUXDEPLOY" --appdir AppDir --output appimage`（`linuxdeploy` 路径省略时默认读取 `PATH` 中的 `linuxdeploy`）；用于仅在空 `AppDir` 中建立基础目录结构（尚未放置 desktop 时退出码 `1` 属预期结果）。
- Qt 工具由应用按实际版本选择。指定原生 `QMAKE` 且插件能据此找到扫描器时，不为“避免混用版本”额外导出 `QT_SELECT`；实际通过 qtchooser 且需要选择安装时才配置它。工具准备入口不替应用选择 Qt 主版本，具体要求见 [Qt 配置](../linuxdeploy_projects.md#apprun-与框架配置)。
- `linuxdeploy/normalize_apprun_paths.sh <AppDir>` 仅供已获准且路径仍不确定的项目临时校准已有搜索变量，优先处理 AppRun.wrapped，没有时处理 AppRun；不生成额外启动逻辑。成品路径确认后，完整固化目录顺序、引号和继承变量的拼接方式，再移除该项目调用，不作为每个项目的默认步骤。证据与处理边界见 [AppRun 路径说明](../Docs/apprun-path-environment.md)。
- `linuxdeploy/copy_nss_runtime.sh <目标 lib 目录> [--with-nspr]` 默认继续复制同一 Debian / Ubuntu 环境的 13 个 NSS 核心库、动态加载模块及校验文件，原单参数调用和复制清单保持不变。只有显式传入 `--with-nspr` 时才额外复制 `libnspr4.so`、`libplc4.so`、`libplds4.so`，形成完整 16 文件集合；不安装依赖、不改启动环境、不替调用方执行符号版本检查。`libnssckbi.so`、`libnssdbm3.so`、`libsoftokn3.so` 及后两者的 `.chk` 优先从完整的 `/usr/lib/<multiarch>/nss/` 取得；该组不完整时，整组改用 `/usr/lib/<multiarch>/`，不跨目录拼接。调用方须提前安装对应运行库及提供 `dpkg-architecture` 的工具，源文件缺失时直接失败。
- `linuxdeploy/prepare_locale.sh <locale 源名称> <字符集> <完整输出目录>` 只创建输出父目录并执行 `localedef --no-archive`，把 locale 数据写入调用方指定的位置，调用方无须为同一次生成重复创建该父目录；不安装软件、不修改宿主 locale、不创建 `.env`，也不改写 AppRun。调用方先安装提供 `localedef`、locale 源与字符集数据的 `locales` 包，在应用解包后、正式 linuxdeploy 部署前单行调用；运行时由 AppRun 设置语言变量及 `LOCPATH`。生成失败直接退出，不回退到宿主 locale。 仅为已判定需要的区域环境生成数据；有中文翻译且明确采用中文界面的 GUI 可使用中文参数，CLI 或没有中文翻译的 GUI 不因此强制中文。locale 不包含软件翻译或输入法模块，语言选择与输入支持分别由应用处理，具体边界见 [linuxdeploy 中文配置](../linuxdeploy_projects.md#中文环境与输入法的适用范围)。
- `linuxdeploy/linuxdeploy-plugin-appimage.sh` 是构建时的输出包装入口。工具准备脚本动态下载并校验官方 `linuxdeploy-plugin-appimage`，从资产中只提取原始插件程序为 `appimage-output`，使其从同一目录找到本次下载的 appimagetool；将包装入口安装为工具目录中的 `linuxdeploy-plugin-appimage`，并链接现有图标与权限准备脚本。linuxdeploy 按官方优先级选中外部入口；根 desktop 和图标部署完成后先准备 AppDir，再原样转交参数和 LDAI 环境给官方输出插件。插件类型、API 与帮助查询直接转交官方，不提前处理空 AppDir；直接 `--appimagetool` 模式不下载或安装这些输出文件。说明见 [linuxdeploy 更新兼容](../Docs/linuxdeploy-update-compatibility.md)。
- `aur/resolve_deb_source.sh` 接收 AUR 包名、架构、工作目录、元数据输出文件和依赖输出文件；默认仅接受同名单包 `.SRCINFO` 中唯一的架构专用 HTTPS DEB 及对应的完整摘要。优先沿用 SHA-256，仅在当前架构没有 SHA-256 时读取 SHA-512；无效或 `SKIP` 的 SHA-256 不会因存在 SHA-512 而被跳过。输出可供 Bash 加载的版本、pkgrel、来源、带算法前缀的 `SOURCE_CHECKSUM`，以及去版本约束后的运行依赖。SHA-256 来源继续输出原有 `EXPECTED_SHA256` 字段；SHA-512 来源不输出空的同名字段，新调用统一读取 `SOURCE_CHECKSUM`。不执行 PKGBUILD，不把其他架构或通用 source 的摘要配给当前 DEB。浅克隆和解析只在公共入口完成。 显式传入 `--with-source-filename` 时才输出 `SOURCE_FILENAME`；按同次 source 的 `名称::URL` 别名或 URL 末段取名，并拒绝空名、路径和换行。原五参数调用不新增字段。可显式传入 `--source-filename <DEB 文件名>`，在通用与当前架构来源中按缓存文件名唯一匹配，并按该组的原索引读取摘要。文件名可用 `{version}` 代表同次快照的 `pkgver`。
- `aur/download_deb_source.sh` 接收 AUR 包名、架构和 DEB 输出文件三个参数。复用上述解析入口，在独立临时目录中读取当前来源和 `SOURCE_CHECKSUM`，再调用 `download/download_file.sh` 按指定算法校验并下载；成功或失败后均清理本次临时元数据。原有三个参数保持不变，不安装应用、不解包、不替调用方选择版本元数据，也不写死应用名或下载地址。 可在三个位置参数后显式启用 `--user-agent`、`--downloader`、`--wayback`、`--deb`、`--version-file`、`--package-version-file`、`--makepkg-source-dir` 和 `--source-filename`；不传选项的调用保持原行为，详见下文。
- `aur/install_and_extract_deb_source.sh` 接收 AUR 包名、AUR 架构、来源工作目录、DEB 路径、解包目录、预期 DEB 包名和 DEB 架构。组合现有来源解析、摘要下载、版本读取、元数据校验、APT 安装和归档解包入口；全部成功后仅向 stdout 返回一行实际版本。保留同次 AUR 快照、来源元数据和依赖清单，不执行 PKGBUILD，也不改旧入口。参数与使用边界见下文。
- `aur/download_tar_source.sh <AUR 包名> <架构> <输出.tar.gz> <元数据输出文件>` 从同次 `.SRCINFO` 读取唯一的架构专用 HTTPS tar.gz 来源和 BLAKE2b-512 摘要。摘要缺失、无效或为 `SKIP` 时拒绝下载；校验通过后写入归档及可由 Bash 读取的版本、pkgrel 和来源元数据。现有 DEB 入口继续使用原调用方式。
- `aur/download_pkgbuild_asset.sh` 从同一份 PKGBUILD 文本读取指定的地址、SHA-256 和版本字段，支持可选的地址处理函数和 JSON 取链接模式，并复用公共下载入口校验文件。成功后写入来源版本，详见下文。
- `download/download_json_asset.sh` 从官方 JSON 取得资产地址与版本，可用本仓库已发布的同版本 SHA-256 校验下载，并支持复用配方取包和签名取链入口。
- `download/download_json_deb_asset.sh` 从官方 JSON 读取 DEB 下载地址与版本，核对文件名及包元数据。可选从文件名读取版本并兼容官方旧摘要，见 [官方 JSON DEB](#官方-json-deb)。
- `download/download_official_deb.sh` 下载动态官网入口指向的 DEB，核对架构和可选包名，返回包内完整 `Version`。可选核对最终 URL 的版本，或启用 IPv4 回退，见 [官网 HTTPS DEB 直链](#官网-https-deb-直链)。
- `download/download_electron_update_asset.sh` 从官方 Electron 更新清单读取版本和匹配资产的 SHA-512，复用公共下载入口校验资产。参数和依赖见 [Electron 更新清单下载](#electron-更新清单下载)。
- `download/download_file.sh <HTTPS URL> <输出文件> [摘要] [User-Agent] [curl|wget|aria2c] [auto|http1.1] [curl 重试间隔] [DNS 备用解析 HTTPS URL]` 保留原下载、重试、超时和原子替换行为。不传摘要时保持原行为；无前缀的 64 位十六进制摘要和 `sha256:<摘要>` 使用 SHA-256，新增的 `sha512:<128 位十六进制摘要>` 使用 SHA-512，`blake2b:<128 位十六进制摘要>` 使用 GNU `b2sum` 校验 BLAKE2b-512。只有发布方确实提供旧式 MD5 时才显式传 `md5:<32 位十六进制摘要>`，其校验用途限于传输完整性。GitHub Release 资产仍须使用官方 SHA-256。摘要格式错误或校验失败时不替换已有输出文件。该扩展不改变其他专用下载入口各自的摘要格式。 第四个可选参数指定客户端标识，显式值优先；省略或传空字符串时，curl / wget 保留原默认标识，aria2c 使用仓库公共配置中的标识；不校验摘要而指定客户端标识时，第三个参数传空字符串。客户端标识包含回车或换行时拒绝下载。第五个可选参数显式选择下载器，默认仍为 `curl`；`wget` 共用原摘要校验、失败清理和原子替换，只用于直达 HTTPS 文件，不跟随重定向。该模式需要已有 `wget` 和 GNU `timeout`，总时限 900 秒，保留证书校验并使用 TLS 1.2；不读取 wget 配置或 netrc，不写 HSTS 文件。 `aria2c` 显式读取 [公共 HTTP 下载配置](./config/download/aria2.conf)，单服务器连接上限和分段数均为 16，最小分段和分块大小均为 1M；配置包含公开的模拟浏览器标识、IPv4 和 gzip 请求设置。它不读取个人 aria2 配置或 netrc；总时限仍为 900 秒，默认 TLS、证书校验、临时输出、原摘要校验、原子替换和失败清理保持不变，不自动跟随 Torrent / Metalink。公共配置按用途归类，规则见 [配置目录](./config/README.md)。
- `download/download_apt_repository_deb.sh` 从调用方指定的 HTTPS APT 仓库读取签名索引，使用指定的官方密钥验证 `InRelease`，核对索引与 DEB 的 SHA-256、大小，以及 DEB 的包名、架构和版本；按 Debian 版本规则选择最高版本，成功后写入 DEB 与来源版本文件，stdout 只返回版本。不安装应用、不配置系统 APT 源；现有下载、版本读取和归档接口保持不变。完整参数与支持范围见下文。
- `download/download_omaha_package.sh` 查询 Omaha 3.0 XML 更新服务，按调用方提供的应用 ID、渠道、平台、架构、下载源、路径前缀和文件名规则选择完整安装包，复用 `download_file.sh` 校验 SHA-256，并核对响应中的文件大小。成功后写入指定的安装包和版本文件，stdout 只返回版本；不安装或执行软件。完整参数、约束及调用方式见下文。
- `download/download_flatpak_ostree.sh <HTTPS .flatpakrepo URL> <Flatpak 应用 ID> <架构> <分支> <检出输出目录>` 复用 `download_file.sh` 下载官方 `.flatpakrepo`，校验其中 HTTPS 仓库地址并解码 `GPGKey`，在隔离临时 OSTree 仓库中强制开启 `gpg-verify=true` 验签拉取并检出 `app/<应用 ID>/<架构>/<分支>` 至尚不存在的输出目录。不安装应用、不拉取 Flathub runtime；完整参数与约束见下文。
- `download/download_verified_with_wayback.sh` 接收官方 HTTPS URL、目标文件、原 SHA-256 或显式带 `sha512:` 前缀的 SHA-512 和可选的 `--deb`、`--user-agent <客户端标识>`、`--downloader curl|wget|aria2c`；先调用 `download_file.sh`，未取得匹配摘要的文件时才查同一 URL 的 Internet Archive 快照，所有候选文件仍须通过原摘要，`--deb` 还核对 DEB 文件类型。 这些选项可以组合使用；`--downloader` 只选择官方文件的下载器，CDX 与归档请求继续使用原 curl 入口。指定的客户端标识统一传给官方文件、快照列表和归档文件请求；未指定时，官方文件使用所选下载器的默认或公共配置标识，CDX 与归档文件使用 curl 默认标识。客户端标识为空、包含回车或换行、选项重复或参数缺失时退出。
- `download/download_html_checksum_asset.sh` 可选接收前置参数 `--json-html <HTML 字段路径>`，随后接收 HTML 校验表或 JSON API 的 URL、完整资产名的 Python 正则、资产目录 URL 和输出文件四个参数。只配对同一表格行中的文件名与 SHA-256，按文件名里的点分数字版本选择最高版本；匹配缺失、摘要冲突或最高版本不唯一时退出。指定 JSON 模式时只读取该字段的非空 HTML 字符串，再执行同一套表格解析；不自动猜测字段。来源和资产均通过 `download_file.sh` 下载，stdout 只返回版本，不安装应用或解包。
- `download/download_html_linked_file.sh <HTTPS 页面> <资源 URL 正则> <输出文件> [SHA-256] [--version-regex <版本正则> --version-file <版本文件>]` 通过 `download_file.sh` 下载 HTTPS 页面，筛选符合 `<资源 URL 正则>` 的唯一 HTTPS 链接并下载目标文件（提供第四参数时同步校验 SHA-256）；成对传入 `--version-regex` 与 `--version-file` 且下载路径与版本路径不重合时，在下载与可选校验通过后写入第一捕获组版本，不含空白字符。
- `download/download_latest_checksum_asset.sh <HTTPS 校验清单 URL> <完整资产名正则> <输出文件>` 下载 HTTPS SHA-256 校验清单（资产名正则须带 `^` 和 `$` 锚点），筛选 64 位十六进制摘要条目后按文件名版本号排序选取最高项，校验文件名不含 `/` 或 `..` 并以同名目录下对应文件名通过 `download_file.sh` 校验下载，成功后仅向 stdout 输出解析到的点分数字版本。
- `download/download_json_checksum_asset.sh <版本 JSON URL> <版本字段> <SHA-256 清单 URL 模板> <资产相对路径模板> <输出文件>` 从 JSON 顶层字段读取点分数字版本，将两个模板中的 `{version}` 替换为同一版本。在清单中按完整相对路径匹配唯一的 SHA-256，由 `download_file.sh` 下载并校验。成功后只向标准输出写入版本号。
- `github/install_and_extract_latest_stable_release_deb.sh` 保留原 GitHub、`--release-tag`（可选在标签后追加 `--by-deb-version`，转交 `github/download_tagged_release_asset.sh --by-deb-version` 按 DEB 实际 `Version` 选包）与 `--checksum` 接口，提供 `--html-checksum [--json-html <HTML 字段路径>] <校验来源 URL> '<完整资产名的 Python 正则>' <资产目录 URL> <下载 DEB 路径> <解包目录> [DEB 包名] [DEB 架构]`。新模式调用上述 HTML 下载入口，在安装前核对 DEB 实际版本及可选的包名、架构；随后复用公共 APT 和归档入口安装并解包同一份 DEB，全部成功后才返回版本。
- `github/publish_release_asset.sh <owner/repo> <资产文件>` 使用调用方的 GitHub 凭据发布到 `latest`。入口以文件名匹配资产，完整分页后替换同名资产。发布失败时退避并重新查询，最多尝试 8 次。
- `github/download_latest_stable_named_asset.sh` 接收仓库、完整固定资产名、目标文件及可选的 DEB 包名和架构。复用正式版本解析器，在最近 100 个 Release 中排除草稿和预发布，按版本排序选择包含该名称唯一资产且具有有效 GitHub SHA-256 的正式版本；版本、下载地址、摘要和资产 ID 来自同次响应中的同一资产，不再另查 `latest`。已由调用方确定的带版本资产名继续定位对应 Release，不会因 `latest` 更新而改选其他文件；不含版本的固定资产名按同一规则选择最新可用正式版本。直链失败时仍用该资产 ID 和现有认证令牌回退，stdout 仅返回版本。参数及可选 DEB 身份校验保持不变；带 `{version}` 的资产仍使用原有模板入口。
- `github/resolve_latest_stable_release_asset.sh [--tag-prefix <标签前缀>] <owner/repo> '<固定资产名或含 {version} 的资产名模板>'` 保留原正式版本、唯一资产和 GitHub SHA-256 选择规则。只有显式传入前置的 `--tag-prefix` 时，才按字面值匹配并移除该非空前缀，再解析余下的可选 `v` 与点分数字版本；前缀不得含空白字符。`github/download_latest_stable_release_asset.sh` 同样在仓库名之前接受该选项，随后仍传入仓库、资产名模板、输出文件和可选的成对 DEB 包名、架构。下载、摘要校验、DEB 身份检查及只向 stdout 返回版本的行为不变；不传选项的旧调用保持原规则。前缀模式不能与 `--latest-with-checksum` 混用。 资产名可以是固定文件名，也可以包含 `{version}`；两者共用同一正式版本筛选、唯一资产匹配和 GitHub SHA-256 校验，固定名不另设应用特判。解析器可在其他选项之前显式接收 `--with-asset-id`，仅在原三行版本、下载地址和 SHA-256 之后追加同一资产的 ID；不传时仍输出原三行。该选项不能与 `--release-tag` 或 `--latest-with-checksum` 同用，原归档和校验清单模式的输出保持不变。 普通文件名或 `{version}` 模板仍按正式版本排序选择，下载入口会同时取得选中资产的 ID 并在直链失败后走认证回退。直链与回退校验同一 GitHub SHA-256，认证下载或校验失败即结束。
- `github/resolve_latest_stable_release_asset.sh` 和 `github/download_latest_stable_release_asset.sh` 接受显式的 `regex:<资产名正则>`，GTK DEB 模板的 `RELEASE_ASSET_PATTERN` 也可使用该值。正则须包含 `{version}`，以最新正式 Release 的点分版本按字面值替换，再对完整文件名匹配。须通过 `GITHUB_TOKEN` 或 `GH_TOKEN` 认证查询，且只接受该 Release 中唯一符合规则的已上传资产。下载校验 GitHub SHA-256，直链失败时使用该资产 ID 认证回退，成功后仍返回 Release 标签版本。零个或多个匹配、缺少有效摘要或下载校验失败时退出。此模式不与 `--release-tag` 或 `--latest-with-checksum` 混用。
- `github/github_api.sh` 的 `github_download_release_asset <owner/repo> <资产 ID> <官方直链> <SHA-256> <输出文件>` 接收已从同一份 Release 元数据解析出的参数。认证回退使用 Actions 凭据或当前 checkout 的 GitHub 认证头，成功校验后才替换输出文件。
- `github/download_latest_stable_release_asset.sh <owner/repo> '<包含 {version} 的资产名模板>' <输出文件> --latest-with-checksum <校验清单资产名> <commit 文件>` 从同一个 `/releases/latest` 响应定位主资产和校验清单，验证两者的 GitHub SHA-256，再用清单中唯一对应的 SHA-256 校验主资产。校验通过并解析 tag 对应的 Git commit 后，写出资产和 commit，stdout 仅返回版本。原资产模板及可选 DEB 参数调用保持原有语义。
- `github/download_tagged_release_asset.sh [--by-deb-version] [--version <精确版本> | --version-prefix <版本前缀>] <owner/repo> <归档标签> '<固定资产名或含 {version} 的资产名模板>' <输出文件> [DEB 包名] [DEB 架构]` 必须使用有效 GitHub 认证凭据读取指定非草稿、非预发布归档标签，在已上传且带有效 GitHub SHA-256 的匹配资产中默认自动选择唯一最高版本（支持归档 Release 同时保留多个历史版本）；传入 `--version` 时精确锁定该版本用于降级或锁版，传入 `--version-prefix` 时仅在指定版本前缀内选最高版本（两者均要求模板含 `{version}` 或启用 `--by-deb-version`，启用锁版的应用须在自身 `docs/hardcoded.md` 与 `README.md` 写明锁定原因及解除条件）。下载先经官方 Release 直链并校验官方 SHA-256，失败后按同一资产 ID 认证回退并校验同一 SHA-256；传入 `--by-deb-version` 时支持 `regex:<^...$>` 完整资产名正则且不可与 `--sha256`、`--checksum-asset` 同用，在逐个完成 SHA-256 校验后读取每个匹配 `.deb` 的实际 `Version`（`dpkg --compare-versions`）选取最高版本，同版本要求 SHA-256 一致并优先保留文件名含版本号的资产；成对提供 DEB 包名与架构时复用 `archive/check_deb_metadata.sh` 核对身份，并确认 DEB 包内 `Version` 与模板提取版本一致，成功后仅向 stdout 输出实际版本。
- `github/download_tagged_release_asset.sh` 可用前置 `--latest` 选择 GitHub 当前正式 Release，此时省略归档标签。可在 `--latest` 之后、其余参数之前指定 `--checksum-asset <校验清单资产名>`，从同一 Release 解析主资产和清单。两项分别校验 GitHub 官方 SHA-256，再用清单中唯一对应条目复核主资产。
- `--latest` 按资产名选包时还接受 `<版本>@<构建标识>` 形式的标签，允许下载地址将 `@` 编码为 `%40`。版本仍从资产名模板提取。显式指定的归档标签和 `--by-deb-version` 沿用原规则。
- `github/download_tagged_release_asset.sh` 支持放在 `--latest` 等已有选项前的 `--release-tag-file <标签文件>`，全部校验成功后额外写出同次 Release 的原始 `tag_name`，stdout 保持原有版本或资产名。前置 `--sha256 <官方 SHA-256>` 只适用于固定标签和固定资产名，且不可与 `--checksum-asset` 混用。API 摘要缺失时使用调用方从发布方取得的官方 SHA-256，API 提供摘要时两者必须一致，格式无效直接失败。直链与同一资产 ID 的认证回退都校验同一摘要。仅有自行计算的历史摘要时仍不能采用这个选项。
- `github/download_repository_file.sh <owner/repo> <分支、标签或提交 SHA> <仓库内文件路径> <输出文件>` 通过认证 API 将引用解析到提交，再从同一提交读取单个文件。需提供 `curl`、`jq`、Python 3 与已有 GitHub 凭据。只接受 Contents API 可直接返回的完整 Base64 文件，核对路径、大小和 Git blob SHA 后原子替换输出，stdout 只返回完整提交 SHA。
- `github/download_latest_stable_release_source.sh <owner/repo> <目标目录> [--archive]` 读取最新非草稿、非预发布 Release。默认仍浅克隆对应标签；仅显式传入 `--archive` 时，将标签解析到具体提交，下载并解包该提交的源码归档。两种方式成功时 stdout 都只返回原始标签。参数、依赖、认证与清理范围见下文的 [GitHub 最新正式 Release 源码](#github-最新正式-release-源码)。
- `github/download_default_branch_source.sh <owner/repo> <输出归档路径>` 校验仓库名格式后加载 `github/github_api.sh` 通过认证查询默认分支最新提交 SHA，复用 `download/download_file.sh` 下载 `https://codeload.github.com/<owner/repo>/tar.gz/<提交 SHA>` 归档至指定路径，并仅向 stdout 输出 40 位十六进制提交 SHA。
- `snap/download_stable_snap.sh <Snap 名称> <发布者账号> <amd64|arm64> <输出.snap> [元数据 JSON 输出] [curl|snap]` 默认从 Snap Store 官方接口选择唯一的 `latest/stable` 条目，核对名称、发布者和架构，下载后校验官方 SHA3-384；成功时 stdout 仅返回实际版本。下载、版本、校验与调用边界见下文。
- `build/prepare_x86_64_workspace.sh` 接收项目根目录、`--skip-create`、一个清理后不创建的一级目录名，以及其余清理后重建的一级目录名。先检查 x86_64 和全部目录名，再只处理这个项目下明确传入的目录；应用自行决定哪些工作目录需要重建。
- `arch/install_packages.sh` 保留 `--base` 和普通包名调用。只有显式指定 `--aur-deb <AUR 包名> <架构> [--user-agent <客户端标识>] [--downloader curl|wget|aria2c] [--wayback] [--source-filename <DEB 文件名>] -- [额外软件包...]` 时，才先安装额外软件包、复用公共 AUR 下载入口准备已校验 DEB，再交由 yay / makepkg 按原 PKGBUILD 校验和安装；使用独立来源缓存及构建目录，详见下文。 显式 `--aur-source <AUR 包名> <架构> <源文件名模板> <源文件输出> <来源版本文件> -- [额外软件包...]` 则保留安装阶段下载的原始来源，按同次元数据重新校验后导出归档及版本，不进行第二次下载。可在分隔符前显式追加 `--snap-stable <Snap 名称> <发布者> <Snap 架构>`，先用官方稳定通道同步本次临时配方，再安装和导出同一份 Snap；完整约束见下文。
- `arch/install_packages.sh --reinstall <Arch 软件包名> [...]` 省略 `--needed` 安装明确列出的包；`--replace <Arch 软件包名> [...]` 使用 `pacman -S --noconfirm --needed --ask 4` 安装并自动确认替换存在提供或冲突关系的已安装包（例如由 `zlib-ng-compat` 替换基础容器中的 `zlib`）。`--aur-source-retry <AUR 包名> <等待秒数>` 仅在 AUR 源文件校验失败时按指定间隔换用新的临时来源目录和构建目录重试一次，继续使用原 PKGBUILD 校验。
- `arch/install_packages.sh --aur-source-retry <AUR 包名> <等待秒数> --https-source <官方 HTTPS 地址前缀> '<源文件名模板>'` 仅适用于同名单包 AUR 配方和一个指定远程源；内部转交同体系的 `aur/install_with_https_source.sh` 执行。用本次取得的 `PKGBUILD` 生成元数据，在 `source` 或当前架构的来源中唯一匹配文件名（`{version}` 代表该配方的 `pkgver`）和同索引的 SHA-256。原地址与指定地址须有相同域名及路径，下载只用 HTTPS。公共下载器先写本次的临时目录，摘要通过后交给同一份配方的 `makepkg` 复核并安装；摘要不符时输出实际字节数、文件类型及实际/预期 SHA-256。连接失败沿用公共下载器的有限重试，仅当未启用归档回退时按摘要不符等待并重新下载一次。直接调用 `aur/install_with_https_source.sh <AUR 包名> <重试等待秒数> <官方 HTTPS 地址前缀> '<源文件名模板>' [--release-fallback <owner/repo> <归档标签>]` 时，等待秒数可设为 `0`（仅尝试一次官方 HTTPS，不睡眠重下）；显式传入 `--release-fallback` 后，官方 HTTPS 下载失败或摘要不符时改用 `github/download_tagged_release_asset.sh --sha256` 从指定归档 Release 获取同名资产并校验同一 AUR SHA-256，再经本地 `sha256sum` 与原配方 `makepkg` 复核安装。
- `arch/install_packages.sh` 也接受 `--qt6`、`--qt5`、`--gtk3`、`--gtk4`。每次调用选择一个图形环境选项，可在其后追加应用所需的 Arch 软件包名，同次交给 yay 安装。根据主程序实际使用的框架和主版本选用对应环境，包组和扩展规则见 [Arch 图形环境依赖清单](../Docs/appimage-build-dependency-list.md#arch-图形环境)。
- `arch/install_packages.sh --local-package <Arch 包文件> <SHA-256> <包名> <架构> <上游版本>` 仅用于调用方已有可信摘要的明确版本归档。对同一份临时副本检查 SHA-256 与包内名称、架构、上游版本，再用现有 pacman 签名策略安装。支持 `.pkg.tar.zst`、`.pkg.tar.xz`、`.pkg.tar.gz`，需有 `bsdtar` 与 `pacman`，调用方先装依赖。成功时 stdout 只返回去掉 epoch 和 pkgrel 的上游版本。
- `arch/get_package_version.sh` 接收一个已安装的 Arch 软件包名，从 `pacman -Q` 读取版本并去掉 epoch 和发行版 `pkgrel`，只向 stdout 输出非空的上游版本。需要保留发行版修订号的应用不要调用该入口。
- `arch/retry_setup_pacman.sh` 仅在共享 Arch 容器初始化步骤通过 `BASH_ENV` 加载，定义 `pacman()` 包装函数接管调用；保留原参数与签名校验，仅在日志同时出现包下载网络失败且未安装任何软件包时按 `5/10/15/20` 秒退避最多重试 5 次。
- `build/install_cargo_crate.sh <crate 名> <安装目录>` 使用 `cargo install --locked` 安装可执行 crate。Cargo 使用当前配置的仓库（默认 crates.io）选择版本，将程序写入 `<安装目录>/bin/`，并保留原有退出状态。构建环境需预先安装 Cargo 和 crate 所需的系统依赖。程序支持 `--version` 时，调用方可用 `build/read_app_version.sh command <安装目录>/bin/<程序名> --field <版本字段编号> -- --version` 读取同次安装的二进制版本，再将该版本传给构建收尾入口。
- `build/install_pypi_package.sh <PyPI 包名> <安装目录> [Python 解释器]` 使用 `pip install --target` 将指定 PyPI 发行包及其全部依赖完整安装到空或尚不存在的 `<安装目录>`，不自动删除已有文件，不依赖宿主 `site-packages`，也不修改系统 Python 环境。构建环境需预先安装 Python、pip 及编译/运行所需的系统依赖。pip 日志写入 stderr；全部安装完成后仅从 `<安装目录>` 读取唯一匹配的包元数据，向 stdout 返回版本号。
- `build/read_app_version.sh` 统一读取构建版本。`package-json <文件路径>` 用 `jq` 读取根对象的字符串 `version`；`pacman <包名>` 复用 `arch/get_package_version.sh`，保留去掉 epoch 和 pkgrel 的规则。`text <来源版本文件>` 读取同次下载保存的版本。`ini <文件路径> --section <节> --key <键>` 读取指定 INI 节中唯一的键，兼容 CRLF 和等号两侧空白。比如 Zotero 可传 `--section App --key Version`。默认只向 stdout 返回非空、无空白字符的版本；可选 `--version-file <路径>` 同步写入构建版本文件，可选 `--desktop <路径>` 仅在该 desktop 缺少 `X-AppImage-Version` 时追加版本。应用在原有版本读取位置保留单行调用；新增来源时扩展公共脚本的来源分支，并补充对应说明和验证。 新增 `command <程序> --field <版本字段编号> -- <程序参数...>` 来源：按指定字段读取程序首行输出，在公共入口校验版本；元数据参数放在 `--` 之前，原三种来源和原参数保持兼容。

- `desktop/write_scheme_hook.sh` 写出 AppImage 启动 hook。hook 把本次实际的 AppImage 路径写成用户级 desktop，`Exec` 使用 `%U`，并且只把调用方传入的协议设为默认程序，不改其它协议的现有默认程序。原因和禁止事项见 [AppImage 自定义协议](../Docs/appimage-scheme-handler.md)。

### curl 的可选 HTTP 协议与重试间隔

`download/download_file.sh` 的前五个参数保持原有含义。第六个可选参数指定 HTTP 协议，第七个指定 curl 的重试间隔；不传时继续自动协商协议，并使用原有的 2 秒固定间隔。第八个可选参数指定 DNS 解析失败时使用的 HTTPS DoH 服务，默认为空。这些选项只在 curl 模式下允许设置为非默认值，不改变 wget、aria2c 的下载参数。

| 参数 | 允许值与含义 | 默认值 |
| --- | --- | --- |
| 第六个：HTTP 协议 | `auto` 保留 curl 的协议协商；`http1.1` 显式传入 `--http1.1`。 | `auto` |
| 第七个：curl 重试间隔 | 非负整数，单位为秒；`0` 使用 curl 默认的指数退避，正整数使用固定间隔。 | `2` |
| 第八个：DNS 备用解析 | HTTPS DoH 服务地址；仅在原请求以 curl 退出码 `6` 失败时启用。空字符串不启用。 | 空字符串 |

每轮请求的重试上限仍为 5 次，原有连接超时、传输超时、HTTPS 限制、校验和原子替换逻辑保持不变。curl 在收到 `Retry-After` 响应头时遵循服务端指定的等待时间；参数依据见 [HTTP/1.1](https://github.com/curl/curl/blob/master/docs/cmdline-opts/http1.1.md)、[重试间隔](https://github.com/curl/curl/blob/master/docs/cmdline-opts/retry-delay.md)及[重试规则](https://github.com/curl/curl/blob/master/docs/cmdline-opts/retry.md)。

显式提供第八个参数后，先按原参数使用默认解析器请求；仅当这一轮最终以 curl 退出码 `6`（域名解析失败）结束时，附加 `--doh-url` 使用指定服务再请求一轮。第二轮沿用原 URL、HTTP 协议、超时和每轮重试上限；其他错误保留原退出码，不进入备用解析。DoH 与目标服务器均保留 TLS 证书校验，不修改系统 DNS、hosts 或代理；服务域名本身仍须能够通过默认解析器解析。备用请求失败时仍返回失败并清理临时文件，摘要校验通过后才替换正式输出。接口依据见 [curl DoH](https://curl.se/docs/manpage.html#--doh-url)。

以下调用位于 GitHub Actions 的应用构建脚本中。尖括号参数须按实际来源替换；示例以空字符串保留摘要和 User-Agent 的位置，下载完成后仍由对应来源入口执行其官方摘要校验。

```bash
# 显式使用 HTTP/1.1 和指数退避重试下载文件。
"$SCRIPT_DIR/../Common/download/download_file.sh" "<HTTPS URL>" "<输出文件>" "" "" curl http1.1 0
```

curl 还接受前置的 `--ipv4`、`--curl-retries <次数>` 和 `--curl-connect-timeout <秒>`，可与 `--print-effective-url` 组合。只作用于文件请求，未指定时沿用地址族协商、5 次重试和 20 秒连接超时。

### 从 JSON 请求取得下载地址

上游要求先取得会话 Cookie，再以 JSON POST 提交原始地址时，用公共下载入口的可选取链接模式。Cookie 地址、POST 地址、请求字段名和返回字段路径由调用方传入。返回字段路径用点分隔，如 `data.url`。需要自定义请求头时，可重复传入 `--resolve-header`。`--` 后仍使用现有位置参数。

```bash
# 获取可下载地址，再使用原有下载器下载并校验文件。
"$SCRIPT_DIR/../Common/download/download_file.sh" \
  --resolve-json-url "<Cookie URL>" "<POST URL>" "<请求字段>" "<返回字段路径>" \
  --resolve-header "<请求头>" -- "<原始下载 URL>" "<输出文件>" "<SHA-256>" "" aria2c
```

两个接口和取到的下载地址都使用 HTTPS。取链接需要 curl 和 jq，Cookie 和自定义请求头只用于请求对应接口。接口请求不跟随重定向，文件下载按所选下载器的既有方式传输和校验。请求失败、返回字段无效或校验失败时，原有目标文件保留。

### 获取本次下载的最终 URL

在 `download/download_file.sh` 的原有参数前加 `--print-effective-url`。该选项只适用于 curl，也可放在 `--resolve-json-url` 之前组合使用。下载和摘要校验通过且目标文件替换成功后，stdout 只返回一行实际下载请求最终到达的 HTTPS URL。启用 DNS 备用解析时，返回成功请求的 URL。摘要校验日志写入 stderr。未启用该选项时，原有调用的输出保持原样。

以下示例用于 GitHub Actions 的应用构建脚本。尖括号参数按实际来源替换。

```bash
# 在同一次下载完成后取得重定向后的最终 URL。
EFFECTIVE_URL="$("$SCRIPT_DIR/../Common/download/download_file.sh" --print-effective-url "<HTTPS 下载 URL>" "<输出文件>")"
```

### Electron 更新清单下载

`download/download_electron_update_asset.sh` 依次接收清单 HTTPS URL、资产目录 HTTPS URL 模板、完整资产文件名模板和输出文件。文件名须包含一个 `{version}`，资产目录可选用 `{version}` 作为一个完整路径段。调用方提前提供 Python 3 和 PyYAML。在 Arch 构建环境中，PyYAML 由 `python-yaml` 软件包提供。

入口用同一份 YAML 的点分数字版本渲染文件名，从 `files` 数组找到唯一与文件名完全一致的 `url`，再将该条目的 Base64 SHA-512 转为十六进制交给公共下载入口校验。清单字段无效、资产缺失或重复、校验失败时返回失败。成功后 stdout 只返回一行版本，下载和校验日志写入 stderr。

调用实例见 [AionUi 构建脚本](../aionui/build_aionui.sh)。该应用把返回版本保存为来源记录，并在解包前另用 [DEB 元数据校验入口](./archive/check_deb_metadata.sh) 核对实际包的架构。

以下示例用于 GitHub Actions 的应用构建脚本。尖括号参数按实际来源替换。

```bash
# 下载并校验清单指定的资产，记录同次下载的版本。
"$SCRIPT_DIR/../Common/download/download_electron_update_asset.sh" "<HTTPS 清单 URL>" "<HTTPS 资产目录 URL>/{version}" '<资产名前缀>{version}<资产名后缀>' "<输出文件>" > "<来源版本文件>"
```

### Snap Store 官方稳定通道

入口为 `snap/download_stable_snap.sh`，前四个位置参数依次是 Snap 名称、发布者账号、架构和输出文件；第五个参数可选，用于输出同次来源元数据 JSON；第六个参数显式选择 `curl` 或 `snap`，省略时保留原 `curl` 行为。调用方提前提供 Bash 4 或更新版本、curl、jq、OpenSSL 及公共下载入口需要的工具；可选来源 JSON 使用 GNU `realpath`。Snap 名称、发布者和输出路径均由调用方指定；架构支持 `amd64` 和 `arm64`。

默认 `curl` 模式查询 Snap Store 官方元数据，只选择 `latest/stable` 中与传入架构一致的唯一条目，同时核对应用名称和发布者账号。版本、下载 URL 与 96 位十六进制 SHA3-384 必须有效；不存在唯一条目或字段不符时直接失败。元数据请求和 Snap 文件下载均显式使用 HTTP/1.1，并保留 5 次重试；重试间隔采用 curl 的指数退避，而非固定 2 秒。文件下载通过 `download/download_file.sh` 的可选参数启用该行为，校验通过后才替换输出 Snap；失败时清理本次临时文件。

`curl` 模式的元数据请求与文件下载均先沿用默认 DNS；仅在各自请求最终返回 curl 退出码 `6` 时，使用 [Cloudflare 官方 DoH 服务](https://developers.cloudflare.com/1.1.1.1/encryption/dns-over-https/make-api-requests/) `https://cloudflare-dns.com/dns-query` 重试一轮。文件下载通过公共入口的第八个可选参数显式启用，其他调用默认不启用。备用解析不改变 Snap Store 官方地址、稳定通道、发布者、架构和 SHA3-384 校验；不会回退旧版本或把失败写成成功。Cloudflare 服务域名仍需能够通过默认 DNS 解析。

成功时 stdout 只输出一行实际版本，下载进度和诊断写入 stderr。应用可将 stdout 重定向到来源版本文件，再在打包元数据阶段用 `build/read_app_version.sh text` 读取。来源版本不代表最终 AppImage 已生成，最终版本仍须在封装成功后由 `build/save_appimage_version.sh` 写入。

以下调用位于 GitHub Actions 的应用构建脚本中。尖括号参数均须按实际来源替换，并提前准备输出文件的父目录。

```bash
# 下载并校验官方稳定通道 Snap，同时保存本次来源版本。
"$SCRIPT_DIR/../Common/snap/download_stable_snap.sh" "<Snap 名称>" "<发布者账号>" "<amd64或arm64>" "<输出.snap>" > "<来源版本文件>"
```

只有显式提供第五个参数时，才在 Snap 通过官方摘要后原子写出来源 JSON，字段为 `name`、`publisher`、`architecture`、`channel`、`version`、`url` 和 `sha3_384`；`channel` 为本次请求的 `latest/stable`；这些值对应同次已校验的稳定通道来源，不重新查询或下载。元数据路径不能与 Snap 输出重合，写入失败会返回失败。原四参数调用的参数与输出保持不变，同样适用上述 DNS 备用解析。

显式选择 `snap` 时，调用方先提供发行版的 Snap 客户端、Python 3、PyYAML、`unsquashfs` 和 GNU `timeout`。入口通过 `UBUNTU_STORE_ARCH` 明确目标架构，执行 `snap download --channel=latest/stable`，同时取得 Snap 和 `.assert`；不启动 snapd 服务，也不安装 Snap 应用。客户端成功完成内存信任库中的签名链与文件校验后，公共入口从同次声明核对名称、Snap ID、发布者账号和修订，从包内 YAML 读取版本与架构，并再次核对 SHA3-384 和大小。缺少必要声明、身份不符或下载失败时停止，不退回旧版。调用方只使用原有一行公共入口，不自行解析客户端下载进度。

显式设置 `SNAP_SOURCE_DIRECTORY` 时，原 `curl` 模式只读取该绝对目录中的普通文件 `source.snap` 和 `source.json`，不重新联网。JSON 中的名称、发布者、架构和稳定通道须与调用参数一致，版本、官方 URL 和 SHA3-384 继续使用原检查；实际文件复制后再次校验摘要，成功后才替换输出。调用方通过 `actions/download-artifact` 只传入当前 workflow run 的来源，缺失或不符时直接失败。每次新 run 都由下载节点重新获取稳定版，不复用其他 run 或仓库的文件。未显式启用的旧调用继续在线下载，位置参数与 stdout 版本接口保持兼容。

本入口不安装应用、不解包、不修改 desktop，也不处理启动参数和资源链接。应用安装使用对应公共安装入口；Snap 解包使用 `archive/extract_archive.sh`，调用方先安装提供 `unsquashfs` 的工具包。具体目录整理和启动兼容处理留在应用目录。

### 官网 HTTPS DEB 直链

`github/install_and_extract_latest_stable_release_deb.sh --url <HTTPS DEB URL> <SHA-256 或空字符串> <下载 DEB 路径> <解包目录> [DEB 包名] [DEB 架构]` 复用公共下载、DEB 元数据校验、APT 安装和归档解包。可选包名与架构成对提供。成功后 stdout 只返回 DEB 的完整 `Version`，保留 epoch 和 Debian 修订号；下载、元数据或安装解包失败时直接退出。

URL 必须使用 HTTPS，不含登录凭据、空白或片段。GitHub 托管资源继续使用原认证 Release 模式，不通过本模式下载。提供官方 SHA-256 时由下载入口校验；官网没有摘要时，该位置明确传空字符串，并在 stderr 记录本次文件的 SHA-256。该记录用于标识实际文件，不作为官方摘要校验的替代。

该入口需要调用方先准备公共 APT 环境、`dpkg-deb` 和 Python 3；安装同一份已下载 DEB 时使用 `--no-update`。安装和解包日志、SHA-256 均写入 stderr，不混入版本返回。原 GitHub、指定标签、校验清单和 HTML 校验来源的接口及版本规则保持不变。

调用由 GitHub Actions 的应用构建脚本执行。以下参数均需按实际来源替换；无官方摘要时将第二个位置参数替换为 `""`。

```bash
# 下载官网 DEB，校验元数据并安装解包，成功后返回实际版本。
VERSION="$("$SCRIPT_DIR/../Common/github/install_and_extract_latest_stable_release_deb.sh" --url "<官方 HTTPS DEB URL>" "<官方 SHA-256>" "$SOURCE_DIR/<文件名>.deb" "$APPDIR" "<DEB 包名>" "<DEB 架构>")"
```

只需独立下载和校验时，使用 `download/download_official_deb.sh <HTTPS URL> <输出 DEB> <预期包名或空字符串> <架构>`。填写 `--sha256 <官方 SHA-256>` 时校验摘要，`--user-agent <标识>` 按需传入客户端标识。`--url-version-regex <ERE>` 匹配最终 URL 后读取第一个捕获组，与包内版本比较时允许额外的 Debian 修订号，适用于 Stacher 等版本可能出现在跳转地址中的入口。未匹配时以实际 DEB 的完整版本为准。腾讯文档可使用 `--ipv4-fallback`，常规下载失败后对同一地址使用 IPv4、HTTP/1.1、8 次重试、3 秒重试间隔和 60 秒连接超时。下载及元数据检查成功才替换 DEB，stdout 只返回完整 `Version`。安装与解包由调用方用已有公共入口分别处理。

### GitHub 最新正式 Release 源码

入口为 `github/download_latest_stable_release_source.sh`，依赖 Bash、curl、jq 和 git。两个位置参数依次是 `owner/repo` 和源码目标目录，由调用方明确提供；目标目录必须非空、不能以 `-` 开头且必须不存在，本入口不清理或覆盖已有目录。可在两个位置参数后显式追加 `--archive`；不追加时保留以下原有克隆流程。

以下调用用于应用构建脚本的下载阶段，由 GitHub Actions 执行。`<owner/repo>` 和 `<源码目标目录>` 均须按实际来源替换：

```bash
# 下载最新正式 Release 标签的源码，成功后取得原始标签名。
SOURCE_REF="$(bash "$SCRIPT_DIR/../Common/github/download_latest_stable_release_source.sh" "<owner/repo>" "<源码目标目录>")"
```

通过 `/releases/latest` 读取最新正式 Release，要求 `draft` 和 `prerelease` 均为 false。标签须为三段点分数字，可带 `v` / `V` 前缀，以及由 `.`、`_`、`+`、`-` 分隔的字母数字后缀；不支持任意分支名或 nightly 标签。随后执行对应标签的浅克隆，不枚举其他标签、不自动初始化子模块，也不安装依赖或编译源码。

默认克隆模式的 Release 查询复用 `github_api.sh`，认证依次取自 `GITHUB_TOKEN`、`GH_TOKEN`、Git 配置中的 checkout 认证头；均未提供时沿用匿名请求。HTTPS 克隆使用 Git 自身的认证配置，本入口不会把 API 令牌另行传给 Git；私有源码克隆所需的 Git 认证须由调用方提前准备。

只有克隆成功后，stdout 才返回一行原始标签，保留前缀与后缀；克隆日志和错误写入 stderr。查询、标签解析或克隆失败时直接返回非零状态，不输出成功标签、不回退旧版本。本入口不下载 Release 二进制资产，也不执行源码摘要或标签签名校验，不能代替需要资产 SHA-256 校验的下载入口。

#### 显式按提交下载源码归档

仅在第三个参数显式填写 `--archive` 时启用；其他第三参数、重复选项或多余参数均被拒绝。它沿用同一次 `/releases/latest` 响应和上述正式标签规则，不切换到默认分支，也不选择 Release 二进制资产。

| 参数 | 含义 |
| --- | --- |
| `<owner/repo>` | 当前软件的 GitHub 上游仓库，由调用方明确指定。 |
| `<源码目标目录>` | 解包后源码的目标目录，必须不存在；普通文件、目录和符号链接均不覆盖。 |
| `--archive` | 先解析正式标签对应的提交 SHA，再下载并解包该提交的源码归档。 |

以下调用放在 GitHub Actions 应用构建脚本的源码准备阶段。尖括号参数均须按实际来源替换：

```bash
# 按最新正式 Release 的具体提交下载并解包源码，成功后取得原始标签名。
SOURCE_REF="$(
  bash "$SCRIPT_DIR/../Common/github/download_latest_stable_release_source.sh" "<owner/repo>" "<源码目标目录>" --archive
)"
```

归档模式先核对认证与工具。需要上述 Bash、curl、jq 和 git，以及 tar 和 GNU coreutils 提供的 `mktemp`、`sha256sum`、`mv`、`basename`、`dirname` 等基础命令。认证仍依次使用 `GITHUB_TOKEN`、`GH_TOKEN` 或 checkout 的 Git 认证头；缺少凭据或认证失败时终止，不改用匿名地址。原两参数克隆模式的认证行为保持不变。

处理顺序：

1. 从精确的 `refs/tags/<标签>` 读取 Git 对象；轻量标签直接取得提交，附注标签逐级解析。对象类型、完整 SHA 无效或出现循环引用时失败。
2. 复用 `github_api.sh`，从该仓库的提交源码归档 API 下载固定提交的 tar.gz，沿用公共 HTTPS、重试和超时参数；解析完成后不再使用标签名下载。
3. 在目标目录的上级创建独立临时目录，通过 `archive/extract_archive.sh` 解包。归档须包含唯一且不是符号链接的顶层目录；取其完整内容作为最终源码目录，不依赖归档顶层目录的名称。
4. 源码准备完成后使用不覆盖模式移动到目标目录，再清理本次临时归档和目录。退出时也清理本次临时目录；按需创建的上级目录保留，不清理调用方的其他文件。

| 输出位置 | 内容 |
| --- | --- |
| stdout | 仅在处理成功后返回一行原始 Release 标签，保留前缀与后缀。 |
| stderr | 实际标签、完整提交 SHA、归档 SHA-256，以及下载、解包和错误日志。 |
| 目标目录 | 对应固定提交的解包源码，不包含克隆产生的 `.git` 元数据。 |

归档 SHA-256 只记录实际下载字节，供构建日志审计；本模式不执行官方摘要比对或标签签名验证。临时归档不作为额外产物保留，也不生成摘要文件。

参数、认证、Release 查询、标签解析、下载、解包、目录交付或清理失败时返回非零状态，不输出成功标签，不回退旧版本或其他来源。目标在准备期间被创建时直接失败，不覆盖其内容。该模式不安装依赖、不编译源码，也不自动初始化子模块。

原两参数调用、浅克隆命令及 stdout 标签接口继续保持原样；未传入 `--archive` 的调用方不会启用归档模式。本次只扩展公共入口与本文说明，不修改应用构建脚本、构建模板或 workflow。

### AUR 来源的独立 DEB 下载

入口为 `aur/download_deb_source.sh`，前三个位置参数继续是 AUR 包名、架构和 DEB 输出文件。默认仍只解析当前唯一来源、按原算法校验下载并清理临时元数据；不自动启用归档、不改变 curl 默认标识、不新增版本检查或版本输出，也不安装或解包应用。旧调用的 stdout 和返回状态保持原有语义。

| 可选参数 | 行为 |
| --- | --- |
| `--user-agent <客户端标识>` | 透传给公共下载入口；归档模式同时用于官方文件、CDX 列表和归档文件。空值、重复参数、回车或换行会被拒绝。 |
| `--downloader <下载器>` | 显式选择官方文件下载器，省略时仍为 curl；可显式选择 wget 或 aria2c。wget 适用于直达 HTTPS 文件，aria2c 读取仓库公共 HTTP 下载配置。摘要校验和来源缓存不变，CDX 与归档请求保持原 curl 行为；重复、空值或未知值在联网前拒绝。 |
| `--source-filename <DEB 文件名>` | 在通用 `source` 和当前架构 `source_<arch>` 中按 makepkg 缓存文件名精确选择一项。支持 `名称::URL` 别名及 `{version}` 占位符。只读取匹配来源组同索引的摘要，来源重复、数组长度不符或选中摘要无效时失败。 |
| `--wayback` | 官方文件未通过原摘要时，复用既有归档入口查同一 URL；SHA-256 和显式 SHA-512 均保持原摘要，不改来源或降低版本。 |
| `--deb` | 下载后通过公共 DEB 元数据入口核对实际完整 Version 与同次 AUR pkgver 相同；不校验调用方未提供的包名或 DEB 架构。 |
| `--version-file <文件>` | 在上述版本核对通过后写入 pkgver，供公共版本读取入口使用。 |
| `--package-version-file <文件>` | 同样核对实际 DEB 版本后，写入同次 AUR 的 `pkgver-pkgrel`，供应用判断程序副本是否需要刷新。 |
| `--makepkg-source-dir <目录>` | 在所有请求的摘要与元数据校验通过后，以同次来源的原文件名或 source 别名原子写入 makepkg 来源缓存，权限 0644；不执行 makepkg、不安装应用。目录不能是根目录或已有普通文件，缓存文件不能与版本输出重合。 |

以下为需要归档和版本文件的组合示例；尖括号参数均按实际来源替换。架构仍由调用方明确提供，客户端标识不在公共代码中固定：

```bash
# 从同次 AUR 来源下载并校验 DEB，按需启用客户端标识、归档和版本输出。
"$SCRIPT_DIR/../Common/aur/download_deb_source.sh" "<AUR 包名>" "<AUR 架构>" "<DEB 输出文件>" --user-agent "<客户端标识>" --wayback --deb --version-file "<来源版本文件>" --package-version-file "<完整包版本文件>"
```

请求任意版本输出时都会校验实际 DEB Version 与 AUR pkgver 完全一致；epoch、预发布或版本改写不做自动裁剪，不能满足该规则的来源不能直接启用这些选项。pkgrel 只写入完整包版本文件，不拼到 DEB Version 上比较。摘要或元数据校验失败时保留已有版本文件；两个版本目标分别通过同目录临时文件替换，不能与 DEB 输出或彼此重合。stdout 仍沿用下载入口的日志，不改成只返回版本。

归档和实际 DEB 检查依赖对应公共入口原有工具；调用方提前准备依赖。本入口继续不执行 PKGBUILD、不安装应用、不新增软件源，也不影响下述 APT 组合入口。

### PKGBUILD 字面量字段中的下载来源

适用于文件的地址、SHA-256 和版本存放在 PKGBUILD 独立变量中的来源。入口将同一份配方作为文本读取，接受行首的单行 `名称=值`，值可使用单引号、双引号或受限的无引号字符。指定字段重复、包含动态赋值、地址或 SHA-256 无效时直接失败。从原始地址成功取得版本时可省略配方中的版本字段。

在 Bash 构建脚本中加载 [公共入口](./aur/download_pkgbuild_asset.sh)。前六个参数依次是配方的 HTTPS 地址、地址字段名、SHA-256 字段名、备用版本字段名、文件输出路径和版本文件路径。将示例中的占位内容按实际来源替换。

```bash
# 加载读取配方并下载文件的公共入口。
source "$SCRIPT_DIR/../Common/aur/download_pkgbuild_asset.sh"

# 从配方读取来源，下载并校验文件，同时保存来源版本。
download_pkgbuild_asset "<PKGBUILD URL>" "<地址字段>" "<SHA-256 字段>" "<版本字段>" "<输出文件>" "<版本文件>"
```

- `--url-regex "<地址正则>"` 使用 Bash 扩展正则检查配方中的原始地址，可限定来源主机及文件名。
- `--version-regex "<版本正则>"` 匹配原始地址。首个捕获组为版本，第二组非空时以连字符追加。正则未匹配时使用配方中的备用版本字段。
- `--resolve-url "<Bash 函数名>"` 调用调用方预先定义的 Bash 函数。函数接收原始地址，仅向 stdout 输出一行最终 HTTPS 地址，诊断信息写入 stderr；函数失败时终止下载。省略该选项时也可直接执行公共脚本。
- `--resolve-json-url "<Cookie URL>" "<POST URL>" "<请求字段>" "<返回字段路径>"` 直接使用公共取链接功能。需要自定义请求头时，追加 `--resolve-header "<请求头>"`，可重复传入。两种地址处理方式只能选其一。
- `--downloader "<curl|wget|aria2c>"` 只选择上游文件的下载器。配方和取链接请求继续用公共 curl 入口。省略该选项时使用现有默认方式。

入口复用 `download/download_file.sh` 完成文件传输和 SHA-256 校验。下载并校验通过后才替换版本文件。下载或校验失败时保留已有文件及版本。校验日志写入 stderr，来源版本通过文件交给后续构建。

对应变量集中赋值时，在该组第一行上方逐字复用以下注释。

| 适用的变量组 | 固定注释原文 |
| --- | --- |
| 构建目录、发布产物和来源版本文件 | `# 设置构建目录、发布产物和来源版本文件的路径。` |
| 上游配方地址和下载签名接口 | `# 设置上游配方和下载签名接口的地址。` |

### 官方 JSON 取包与同版本摘要核对

[`download/download_json_asset.sh`](./download/download_json_asset.sh) 依次接收官方 JSON 地址、提取资产地址的 jq 表达式、允许的地址正则、版本正则、发布仓库、软件键、发布资产名、输出文件和版本文件。版本正则用于匹配资产文件名，第一个捕获组用于版本，可选的第二个组用连字符追加。

- `--metadata-alternate <JSON URL>` 在首个官方配置请求失败、未返回有效资产链接或文件名中的完整版本与已校验清单不一致时，尝试另一个官方配置地址。两个配置均无匹配时停止。
- `--pkgbuild <URL> <地址字段> <SHA-256 字段> <版本字段>` 优先复用配方下载入口，失败后使用官方 JSON 取包。
- `--resolve-json-url` 及其 `--resolve-header` 参数沿用 [PKGBUILD 入口的取链用法](#pkgbuild-字面量字段中的下载来源)，应放在上述来源选项之后。

JSON 路线先使用受认证的 GitHub 查询和公共 Release 下载入口校验 `latest` 的 `software_versions.json`，再按软件键和发布资产名读取完整版本及 SHA-256，并核对该 SHA-256 与 Release 附件摘要一致。只接受与清单完整版本一致的资产链接。最终下载通过公共入口校验同一 SHA-256，完成后才保存版本文件。

### 官方 JSON DEB

`download/download_json_deb_asset.sh [选项] <元数据 URL> <版本 jq> <资产 URL jq> <允许 URL 正则> <文件名模板> <DEB 包名> <架构> <输出 DEB> [摘要 jq]` 默认从 JSON 取版本，严格比对文件名和 DEB 的完整版本、包名、架构。提供摘要字段时校验通过才交付。

- `--user-agent <标识>` 同时作用于元数据和 DEB 请求。
- `--filename-version <ERE>` 从去掉查询参数和片段后的 URL 文件名取第一个捕获组作为点分数字版本。JSON 的版本字段存在时须包含同一完整版本，亦可直接将版本 jq 参数传成 `null`。此模式可用空包名仅核对版本和架构。
- `--allow-deb-revision` 允许 DEB 的完整版本在来源版本后附加 Debian 修订号，stdout 仍返回来源版本。
- `--allow-md5` 要求指定发布方的摘要 jq 字段，按十六进制长度区分 SHA-256 和旧式 MD5。摘要缺失、格式无效或校验不符均停止。飞书的官网 JSON 提供旧式摘要时可启用。

### Arch 安装时复用已校验的 AUR DEB

入口为 `arch/install_packages.sh` 的显式 `--aur-deb` 模式。默认读取唯一的架构专用 DEB。配方包含通用来源或多个文件时，可以显式传入 `--source-filename` 选择主 DEB。其他来源由原配方下载和校验。安装阶段也可按需传入 `--downloader curl|wget|aria2c`，以及公共下载的客户端标识或同 URL 归档能力。其他 AUR 包可继续使用原包名接口。

```bash
# 安装阶段先校验官方来源，再按原 AUR PKGBUILD 安装应用及依赖。
"$SCRIPT_DIR/../Common/arch/install_packages.sh" --aur-deb "<AUR 包名>" "<架构>" --user-agent "<客户端标识>" --wayback -- "<额外软件包>"
```

`--` 必须提供，用于分隔下载选项和额外包名；额外包名可以为空。先用原 yay 参数安装额外软件包，再调用 `aur/download_deb_source.sh --makepkg-source-dir`，不复制来源解析、摘要或归档实现。下载选项只在显式传入时启用。应用仍通过 `yay -S --noconfirm --needed` 安装，原 PKGBUILD、所有来源摘要及依赖处理保持生效；没有跳过 makepkg 校验，也不改 AUR 文件。

本次 yay 通过 `SRCDEST` 读取已校验文件，并用 `--builddir` 指向新的独立构建目录。两者需要同时使用：makepkg 优先读取 PKGBUILD 所在目录中的同名源文件，旧目录中的错误响应会盖过正确的来源缓存。临时根目录权限为 0711，两个子目录为带粘滞位的 01777，仅限本次缓存和构建目录，供构建环境的非 root 用户使用；不固定用户名，不改 yay 全局配置。构建环境的 yay 包装器须保留传入环境，当前共享 Action 的 `sudo -HE` 满足此条件。

额外包安装、下载或应用安装失败时直接返回失败；退出时只删除本次创建的临时目录。该入口不写应用版本文件、不代替后续独立下载，也不改 AppDir 或封装流程。原 `--base` 包清单、普通包名调用和下述 APT 组合入口保持原行为。

依据：[makepkg 的来源缓存](https://man.archlinux.org/man/makepkg.conf.5.en#OPTIONS)、[makepkg 环境与来源校验](https://man.archlinux.org/man/makepkg.8.en#ENVIRONMENT_VARIABLES)、[yay 的 builddir](https://github.com/Jguer/yay/blob/0938a75e98e63648ebf6e22ece6b4a30ec11a907/doc/yay.8)。官方定义了缓存与构建目录的用途；这里的预下载衔接属于本仓库兼容处理。

### Arch 安装时导出同次 AUR 原始来源

入口为 `arch/install_packages.sh` 的显式 `--aur-source` 模式。适用于需要安装 AUR 应用及依赖，同时将本次下载的完整原始安装包用于后续打包的流程。该模式与预下载 DEB 的 `--aur-deb` 分开，原 `--base`、普通包名和 `--aur-deb` 调用保持原行为。

参数依次为 AUR 包名、AUR 架构、源文件名模板、源文件输出路径和来源版本文件，之后可以提供 `--snap-stable <Snap 名称> <发布者> <Snap 架构>`，随后必须提供 `--`，再列出额外软件包；额外包名可以为空。源文件名模板可含 `{version}`，由实际安装的上游版本替换。仅接受安全的单个文件名，不能包含目录。

以下调用位于 GitHub Actions 的应用构建脚本中，工作区初始化后执行。尖括号参数须按实际来源替换；模板中的 `{version}` 保留给入口展开。调用方提前提供标准 Arch 构建环境、yay、Python 3 及基础工具。

```bash
# 安装 AUR 应用及依赖，导出同次校验通过的原始来源和版本。
"$SCRIPT_DIR/../Common/arch/install_packages.sh" --aur-source "<AUR 包名>" "<AUR 架构>" "<软件名>-{version}.<扩展名>" "<来源输出路径>" "<来源版本文件>" -- "<额外软件包>"
```

未提供 `--snap-stable` 时，入口先通过普通安装模式准备额外软件包，再为应用安装创建独立 `SRCDEST` 和 `--builddir`，由 `yay -S --noconfirm --needed` 按原 PKGBUILD 下载、校验和安装。临时根目录为 0711，来源与构建子目录为带粘滞位的 01777，仅供本次非 root 构建使用；共享 Action 的 yay 包装器通过 `sudo -HE` 保留 `SRCDEST`，不改全局配置。

安装成功后，公共版本入口读取去掉 epoch 和 pkgrel 的实际版本，并与本次构建目录 `.SRCINFO` 的 `pkgver` 逐字核对。当前仅支持包基名与包名相同的单包配方，传入架构必须属于该配方或配方为 `any`。按源文件名在通用 `source` 和当前架构 `source_<架构>` 中唯一匹配，从同组、同索引取摘要；选中来源须为不含登录凭据的 HTTPS 地址。

导出前重新校验独立缓存中的普通文件；优先使用同组 SHA-256，只有该组没有 SHA-256 时才使用 SHA-512。摘要缺失、数量不匹配、无效或为 `SKIP` 时直接失败，不通过切换算法绕过无效摘要。复制到临时输出的字节同步参与摘要计算，校验通过后原子替换指定归档，再原子写入来源版本文件。导出阶段不重新下载、不解包，应用版本随 AUR 配方更新。

该模式要求本次安装实际留下指定原始文件和构建元数据；已有应用被 `--needed` 跳过或所需缓存缺失时返回失败，不把系统安装目录当作原始来源。任一步骤失败均停止，退出时只删除本次临时缓存和构建目录，已完成的系统安装不回滚。源文件与版本分别原子写入，版本写入失败时仍返回失败，不继续封装。版本写入文件，stdout 保留包管理器日志，不作为版本返回接口；最终 `dist/version.txt` 仍由应用在封装成功后调用公共保存入口生成。

来源缓存与环境规则依据见 [makepkg.conf](https://man.archlinux.org/man/makepkg.conf.5.en#OPTIONS)、[makepkg](https://man.archlinux.org/man/makepkg.8.en#ENVIRONMENT_VARIABLES)及 [yay](https://github.com/Jguer/yay/blob/0938a75e98e63648ebf6e22ece6b4a30ec11a907/doc/yay.8)。同次来源导出属于本仓库公共组合能力；具体来源身份、归档格式和资源布局仍由调用方明确指定。

#### 可选：AUR 安装使用官方稳定版 Snap

仅在 `--aur-source` 的五个位置参数之后、`--` 分隔符之前显式传入 `--snap-stable` 时启用。三个选项值依次为 Snap 名称、发布者账号和 Snap 架构；AUR 架构与 Snap 架构必须对应 `x86_64` / `amd64` 或 `aarch64` / `arm64`，均由调用方明确给出。源文件名模板必须含 `{version}` 并以 `.snap` 结尾。

调用位于 GitHub Actions 的应用构建脚本中，以下尖括号参数须按实际来源替换：

```bash
# 用官方稳定通道同步本次 AUR 配方，安装并导出同一份已校验 Snap。
"$SCRIPT_DIR/../Common/arch/install_packages.sh" --aur-source "<AUR 包名>" "<AUR 架构>" \
  "<软件名>-{version}.snap" "<Snap 输出>" "<来源版本文件>" \
  --snap-stable "<Snap 名称>" "<发布者>" "<Snap 架构>" -- "<额外软件包>"
```

1. 通过普通安装模式准备额外包，再用 `yay -G` 只获取 AUR 配方及配套文件，不先下载或安装其中的旧版 Snap。
2. 复用 `snap/download_stable_snap.sh` 下载一份官方 `latest/stable` 包，核对发布者、架构与 SHA3-384，并保留同次来源 JSON。
3. 调用 [prepare_snap_source.py](./aur/prepare_snap_source.py)，要求新旧 URL 属于同一个官方 Snap ID。仅同步本次临时 PKGBUILD 的 `pkgver`、选中来源及同组同索引的 SHA-256 / SHA-512，其他来源、摘要、依赖与 package 函数保持原样。新摘要由通过官方 SHA3-384 的文件计算，不设置 `SKIP`，不关闭 makepkg 校验。
4. 配方同步助手同时输出本次配方声明的运行、构建和检查依赖，仍由公共安装入口准备；版本约束保留在 PKGBUILD 中，由 makepkg 再次核对。随后按临时配方目录的实际所有者确定非 root 构建用户，不固定用户名。在同一目录直接执行 `makepkg --printsrcinfo` 和 `makepkg --syncdeps --install --noconfirm`，重新生成元数据并安装；`SRCDEST` 仅在该子 Shell 中导出，不再通过 yay 重建应用安装事务。该模式不传 `--needed`，确保执行本次配方安装。
5. 实际安装版本必须先与本次 Snap Store 响应中的版本逐字一致，否则停止，不导出或发布。通过后继续核对重新生成的 `.SRCINFO` 和缓存摘要，再输出完整 Snap 与来源版本。安装、导出和后续 AppImage 解包使用同一份 Snap，不发生第二次 Snap 下载。

配方同步只支持同名单包、普通 `pkgver` 赋值，以及与 `.SRCINFO` 一一对应的普通来源和摘要数组；选中来源可使用 `pkgname` / `pkgver` 变量。选中来源的校验只支持有效 SHA-256 / SHA-512；其他算法、动态数组或来源身份不符时停止，不猜测或绕过。只修改本次临时配方，不回写远端 AUR，也不修改 yay 全局配置；官方查询、下载、校验、配方同步或安装失败时直接停止，不退回旧版来源。

配方获取依据为 [yay 的获取选项](https://github.com/Jguer/yay/blob/0938a75e98e63648ebf6e22ece6b4a30ec11a907/doc/yay.8)。元数据生成、依赖核对及安装依据为 [makepkg](https://man.archlinux.org/man/makepkg.8.en)，root 构建环境通过 [sudo](https://man.archlinux.org/man/sudo.8.en) 切换到配方所属用户并保留来源环境。配方同步助手只向 stdout 输出去掉版本约束的依赖名称，诊断写入 stderr，列表由安装入口保存到本次临时文件。这是显式启用的公共组合能力，不改变未传选项的安装和来源导出模式。

### AUR 来源中的官方 DEB

入口为 `aur/install_and_extract_deb_source.sh`。在应用 build 的“下载并准备应用”阶段单行调用，依次传入 AUR 包名、AUR 架构、来源工作目录、下载 DEB 路径、解包目录、预期 DEB 包名和 DEB 架构，共七项。所有参数均由调用方明确提供；AUR 与 DEB 的架构名称分别传入，不在公共代码中猜测映射关系或固定应用。

```bash
# 下载并校验官方安装包，将其安装到构建环境并解包到 AppDir，成功后返回版本号。
VERSION="$("$SCRIPT_DIR/../Common/aur/install_and_extract_deb_source.sh" "<AUR 包名>" "<AUR 架构>" "$SOURCE_DIR" "$SOURCE_DIR/<软件名>.deb" "$APPDIR" "<DEB 包名>" "<DEB 架构>")"
```

示例中的 `<…>` 须按本次实际来源替换。调用方先通过现有工作区入口准备来源目录，再通过公共 APT 入口安装构建依赖并更新索引；本入口安装本地 DEB 时使用 `--no-update`。依赖沿用现有子入口所需的 Bash、git、curl、dpkg-deb、APT 及基础工具，不另外安装 Arch 环境。

来源选择继续由 `resolve_deb_source.sh` 负责：仅接受同名单包、唯一的架构专用 HTTPS DEB 和对应的有效摘要；沿用 SHA-256 优先及 SHA-512 兼容规则，不执行 PKGBUILD 或 makepkg。下载继续复用 `download_file.sh`；版本读取和包身份核对分别复用 `build/read_app_version.sh`、`archive/check_deb_metadata.sh`。本入口要求 DEB 完整 Version 与 AUR `pkgver` 精确一致，且实际包名、架构与传入值一致；AUR `pkgrel` 不作为 DEB 版本的修订号。版本改写或与此规则不符的 AUR 包不能直接套用该入口。

元数据校验通过后，使用同一份 DEB 依次完成系统安装和原布局解包。只在全部步骤成功后返回一行版本；下载、摘要、版本、包名、架构、安装或解包失败时直接退出，不返回成功版本、不继续后续步骤。日志写入 stderr，应用不再重复解析来源、读取版本、校验、安装或解包。系统安装失败可能留下包管理器的中间状态，解包失败可能留下已写出的文件；本入口不自动回滚这些操作。

来源目录会保留 `<来源工作目录>/<AUR 包名>/`、`source.env` 和 `dependencies.txt`，供应用专属补丁使用同次桌面资源与依赖清单；再次调用时沿用解析入口的规则，重新取得该 AUR 包目录并更新两份元数据。解包目录须与来源工作目录分开；应用的目录布局调整、桌面资源修复及运行库处理仍放在自身 `patches/`。这里的版本返回不写最终 `dist/version.txt`，最终版本保存继续由原封装入口负责。

旧 `aur/resolve_deb_source.sh` 和三参数 `aur/download_deb_source.sh` 的参数、输出、清理与下载行为保持不变；既有应用不会自动转用新入口。本次只补公共组合能力，不变更应用 build、AppRun 或 workflow。

### 本地 DEB 元数据校验

入口为 `archive/check_deb_metadata.sh`，依赖 Bash 和 `dpkg-deb`。四个位置参数依次是 DEB 文件、预期完整版本、预期包名、预期架构；不检查的字段传空字符串，至少指定一项。只读取指定字段并逐字比较，保留版本的 epoch、预发布标记和 Debian 修订号，不把 Release tag 或文件名猜作 DEB 版本。

来源入口已核对这些字段时，应用不要再次校验。仅当当前下载入口不负责 DEB 身份检查时，在安装或解包前单行调用；所有预期值由调用方根据已核实的本次来源传入，不在公共脚本中固定应用名称或架构。

```bash
# 安装前核对本次来源对应的 DEB 完整版本、包名和架构。
"$SCRIPT_DIR/../Common/archive/check_deb_metadata.sh" "<DEB 文件>" "<预期完整版本>" "<预期包名>" "<预期架构>"
```

成功时返回 0 且不输出内容；参数数量错误或三个预期值全空时返回 2，文件无法读取、字段不符或工具失败时返回非零状态，诊断写入 stderr。本入口不下载、安装、解包、修改文件或执行包内维护脚本；元数据相符也不能代替官方来源和摘要校验。

兼容范围：JSON 下载入口仍核对三个字段；签名 APT 下载入口仍核对签名索引对应的三个字段，全部成功后才替换输出。GitHub 固定资产名与版本模板入口仍仅在显式提供包名和架构时核对这两项，不强求 DEB Version 与 Release tag 一致，也保留未指定检查时下载其他资产的能力。HTML DEB 安装入口仍核对版本及调用方传入的可选包名、架构，失败时不会进入安装与解包；原 GitHub、`--checksum` 和 `--json-html` 调用参数及版本 stdout 均保持原样。

### 签名 APT 仓库中的官方 DEB

入口为 `download/download_apt_repository_deb.sh`，依赖 Bash、Python 3、curl、GnuPG（`gpg`、`gpgv`）、`dpkg` 和 `dpkg-deb`。调用方提前准备依赖；脚本只查询和下载，不安装应用、不执行维护脚本、不添加系统软件源，也不读写宿主机的 GnuPG 密钥目录。

参数依次为：HTTPS 仓库根地址、suite、component、DEB 包名、架构、HTTPS 官方公钥地址、DEB 输出文件和来源版本文件，共八项。可选第九项为索引架构，省略时与 DEB 架构相同；显式传入时分别核对索引架构和包架构，例如从 `binary-amd64` 索引选择 `Architecture: all` 的包。应用名称、仓库、密钥、渠道、架构和输出路径均由调用方指定；不存在内置应用或固定版本。下面的调用放在应用 build 中，所有 `<…>` 均须按当前官方来源替换。

```bash
# 下载并校验官方 APT 仓库中的当前 DEB，同时记录来源版本。
"$SCRIPT_DIR/../Common/download/download_apt_repository_deb.sh" "<HTTPS 仓库根地址>" "<suite>" "<component>" "<DEB 包名>" "<架构>" "<HTTPS 官方公钥地址>" "<DEB 输出文件>" "<来源版本文件>" [索引架构]
```

支持常规 `dists/<suite>/` 布局中的 `InRelease`，以及所选 component、架构对应的 Packages.xz、Packages.gz、Packages；优先使用 XZ，其次 gzip，只有签名索引缺少两种压缩格式的记录时才选择明文。索引中的 DEB 路径须位于仓库根目录下的 `pool/`。不支持 flat 仓库、未签名仓库或仅提供 `Release` 与独立签名的来源，不自动切换其他仓库。

Release 可能登记明文索引的摘要，而服务器实际只发布压缩索引。此前的明文优先顺序会在这种仓库中请求不存在的文件或 by-hash 地址并返回 404，故格式选择改为压缩优先；不能仅凭明文摘要存在就认定该文件可下载。选定格式后的下载、签名、摘要和大小校验仍保持原有失败即退出的行为。

公钥地址须来自调用方核实的官方来源，可提供二进制或 ASCII armored 公钥。验签前先按 RFC 4880 严格拆分单一明文签名块的 `InRelease`（拒绝多块拼接或尾随杂项），再通过 `gpgv --status-fd 1` 对同一正文和独立签名块验签；对于同时附带多把官方轮换密钥签名的仓库（例如 Debian 正式发行版），要求调用方指定的官方公钥至少产出一条有效的 `GOODSIG`/`VALIDSIG`，且不得存在损坏、过期、吊销或非缺公钥错误，才允许其余未提供公钥的签名返回 `NO_PUBKEY`。随后核对 suite、component 和架构；存在 `Valid-Until` 时同时检查有效期。Packages 的摘要与大小取自已验证的 Release；仓库声明 `Acquire-By-Hash: yes` 时使用相应摘要地址，避免索引更新时混入其他快照。签名、索引摘要或下载失败时直接退出，不关闭校验，也不退回其他格式或旧版本。

只匹配传入的包名和精确 DEB 架构，不自动改用其他架构或 `all` 包；签名 Release 的架构字段及 Packages 路径使用索引架构。版本通过 `dpkg` 校验并比较，保留 epoch、预发布标记和 Debian 修订号。同一版本的路径、摘要或大小冲突，以及最高版本存在多种等价写法时直接失败。最终 DEB 必须同时符合签名索引中的 SHA-256、大小、Package、Architecture 和 Version。

全部校验通过后才替换两个输出文件。参数、元数据、签名、下载或校验失败时保留已有 DEB 和来源版本文件，并清理本次临时目录；下载仍复用原有 `download_file.sh` 的重试、超时及摘要处理，并在首轮遇到连接、TLS 或传输超时等瞬时网络错误时自动回退为 IPv4、HTTP/1.1、60 秒连接超时、8 次重试和 3 秒间隔重下同一地址（仍执行完整签名、摘要、大小和元数据校验）。成功时 stdout 只有一行版本，诊断和摘要日志写入 stderr。

来源版本文件只描述本次实际下载的 DEB，可在打包元数据阶段用原有 `build/read_app_version.sh text "<来源版本文件>"` 读取；不能代替最终 AppImage 生成后才写入的 `dist/version.txt`。安装和解包继续由调用方分别使用已有公共入口完成。本次新增入口不改变旧接口和既有应用调用。

#### 同一版本的多个包

使用 `download/download_apt_repository_deb.sh --batch <HTTPS 仓库根地址> <suite> <component> <HTTPS 官方公钥地址> <新输出目录> <包名:架构[:索引架构]> <包名:架构[:索引架构]> [...]`。各架构的索引使用同一次签名验证通过的 `InRelease`，同一索引只下载一次。第一项按 Debian 规则选择最高版本，其他包必须存在完全相同的完整版本。批量模式还接受签名索引指向同一 suite、component 与索引架构目录中的 DEB。

所有包均通过 SHA-256、大小和包元数据校验后才交付目录，其中包含 `<包名>_<架构>.deb` 和 `version.txt`，stdout 只输出该完整版本。任一包缺少匹配版本或校验失败就停止。Wine Staging 可把 `wine-staging-amd64:amd64` 放在第一项，再传 `wine-staging:amd64` 和 `wine-staging-i386:i386`。

### Omaha 更新服务中的完整安装包

适用于 Omaha 3.0 XML 更新服务提供完整安装动作、包名、大小和 SHA-256 的来源。入口依赖 Bash、Python 3 和 curl；应用 ID、渠道、系统信息、来源限制及输出位置全部由调用方传入，不在公共代码中写死应用名称或下载域名。它只查询和下载，不运行安装动作中的程序或参数。

参数依次为：服务 URL、应用 ID、渠道、平台、系统版本、架构、允许的 HTTPS 源、解码后的目录前缀、安装包文件名正则、安装包输出文件、版本输出文件。所有参数均须非空。版本文件是下载阶段的来源元数据，不能代替最终 AppImage 成功后生成的 `dist/version.txt`。

在应用 build 中单行调用；将所有 `<…>` 替换为当前来源的实际参数。文件名使用 Python 正则，必须包含 `{version}`，该占位符以响应版本的字面值替换后匹配完整文件名。其他正则量词不变，不接受路径、差分包或与安装动作不匹配的包。

```bash
# 查询当前版本，校验并下载完整安装包，同时记录来源版本。
VERSION="$("$SCRIPT_DIR/../Common/download/download_omaha_package.sh" "<服务 URL>" "<应用 ID>" "<渠道>" "<平台>" "<系统版本>" "<架构>" "<允许的 HTTPS 源>" "<解码后的目录前缀>" '<文件名正则，包含 {version}>' "<安装包输出文件>" "<版本输出文件>")"
```

允许的 HTTPS 源只包含协议、主机和可选端口；目录前缀必须是解码后以 `/` 开始并结束的规范目录。响应须包含唯一匹配所请求应用 ID 的条目和唯一完整安装动作，并且只能有一个地址同时符合下载源和目录限制；不选择不确定的包或自动切换其他来源。

SHA-256 接受 64 位十六进制或解码后恰为 32 字节的标准 / URL 安全 Base64；大小必须为正整数，版本须为一至四段点分数字。无更新、状态错误、匹配不唯一、元数据缺失、摘要无效、下载失败或大小不符均直接失败；协议、下载或校验失败时不覆盖已有安装包与版本文件。下载使用隔离临时目录，退出时清理本次临时文件。

### 官方 Flatpak OSTree 仓库检出

适用于官方通过 HTTPS `.flatpakrepo` 与 GPG 签名 OSTree 仓库发布 Linux 桌面应用的来源。入口依赖 Bash、Python 3、curl（经 `download_file.sh`）和 `ostree`；仓库地址、应用 ID、架构、分支与检出目录全部由调用方传入，不在公共代码中写死应用名称或域名。它只做 GPG 验签拉取与文件检出，不安装应用、不启动 Flatpak 守护进程，也不拉取 Flathub runtime。

参数依次为：HTTPS `.flatpakrepo` URL、Flatpak 应用 ID、架构（如 `x86_64`）、分支（如 `stable`）、检出输出目录。所有参数均须非空，且输出目录不能为 `/` 或任何已存在的路径。

```bash
# 从官方 Flatpak 仓库 GPG 验签拉取并检出应用文件。
"$SCRIPT_DIR/../Common/download/download_flatpak_ostree.sh" "<HTTPS .flatpakrepo URL>" "<Flatpak 应用 ID>" "x86_64" "stable" "work/checkout"
```

`.flatpakrepo` 中的 `[Flatpak Repo]` 必须提供合法 HTTPS `Url=` 与有效 Base64 `GPGKey=`；临时 OSTree 仓库强制启用 `gpg-verify=true`，拉取或验签失败时退出并自动清理临时目录；输出路径已存在时拒绝执行，检出成功后只移动到尚不存在的目标目录，不删除或覆盖已有路径。

### HTML 校验表中的官方 DEB

适用于官网用 HTML 表格列出文件名与完整 SHA-256、安装包位于独立下载目录的来源。需要 Bash、Python 3 和 `dpkg-deb`；构建依赖及 APT 索引仍由调用方提前准备。表格列顺序不限，文件名和摘要必须分别位于同一行的完整单元格内，可以包含 `code` 或链接等标签。

在应用 build 中使用下面的单行公共调用；将所有 `<…>` 替换为当前来源的实际参数。正则采用 Python 语法，必须包含 `^` 和 `$`，明确软件、稳定版本文件名、平台和架构；不匹配其他组件或预发布包。资产目录是没有查询参数或片段的 HTTPS 目录地址。

```bash
# 下载并校验官方安装包，将其安装到构建环境并解包到 AppDir，成功后返回版本号。
VERSION="$("$SCRIPT_DIR/../Common/github/install_and_extract_latest_stable_release_deb.sh" --html-checksum "<官方 HTML 校验表 URL>" '<完整资产名的 Python 正则>' "<官方资产目录 URL>" "$SOURCE_DIR/<软件名>.deb" "$APPDIR" "<DEB 包名>" "<DEB 架构>")"
```

版本来自匹配文件名中的首个点分数字版本，并在安装前与 DEB 的 `Version` 严格核对。匹配的每一行均须有唯一摘要，同一文件重复列出时摘要必须一致；最高数字版本必须只对应一个文件。下载或校验失败不会回退到较旧版本，不会转用页面中的其他链接。包名和架构可以同时省略；传入时必须成对提供。

若官网公开 API 将同一校验表放在 JSON 字段中，在 `--html-checksum` 后添加 `--json-html "<HTML 字段路径>"`，并将来源 URL 替换为官方 API 地址。字段路径由点分隔的对象键组成；字段缺失、JSON 无效、值不是非空字符串或表格无有效匹配时直接失败，不回退网页、不猜测字段，也不关闭 SHA-256 校验。原来的普通 HTML、GitHub 和 `--checksum` 调用保持兼容。

页面 URL、JSON 字段、下载目录、程序名称和版本均不写死在公共脚本内。仅当全部下载、元数据检查、系统安装和解包成功时，stdout 才返回一行版本；调用方不再另写来源解析脚本，也不重复安装、解包或读取版本。

### 可选的最终产物检查与收尾

- `build/check_appimage_artifact.sh` 接收最终 AppImage 路径和 SHA-256 文件路径，确认产物非空且可执行，再以原 `sha256sum | tee` 方式生成校验文件。应用在生成正式产物后自行决定何时调用；图形检查仍独立按需调用。
- `gui/check_appimage_gui.sh` 仅由确有需要的应用显式调用，不是所有 AppImage 的默认步骤。参数依次是最终 AppImage 路径、1～20 秒上限、隔离工作目录、会话顺序（`timeout-dbus-xvfb`、`xvfb-dbus-timeout` 或 `timeout-xvfb`）、成功规则（`timeout-only` 或 `timeout-or-zero`）、调用方的致命日志正则、可选窗口标题正则，以及 `--` 后的应用参数。空窗口标题只检查进程存活和日志，不声称确认了可见窗口；非空标题还要求 Xvfb 中找到存活的可见窗口。调用方可在命令前设置应用专属环境变量，公共入口不添加 `--disable-gpu` 等应用参数。该检查不验证登录、代理、中文输入或实机功能。
- `linuxdeploy/package_appimage.sh` 可在显式传入版本号与版本文件路径后，将 `--no-appstream` 作为第七个参数传入。该模式保持 `--no-appstream --runtime-file <runtime> <AppDir> <输出文件>` 的参数顺序，供需要保留该封装方式的应用调用。 正式产物生成且非空后，公共入口将该 AppImage 文件的权限统一为 `0755`，然后继续原有验证、SHA-256 输出和版本保存流程。
- `build/finish_appimage_build.sh` 在调用方完成所有检查后接收版本号、`version.txt` 路径和原成功提示，按顺序写入版本文件并输出提示；不负责打包、图形检查或发布。已有 `Common/linuxdeploy/package_appimage.sh` 同时承担封装和版本写入，使用该入口的应用不需要重复调用收尾函数。
- `appimage/prepare_appdir_for_appimagetool.sh` 接收一个 AppDir。拒绝空路径、根目录和无效目录。只对该目录执行 `chmod -R a-s,a+rX`，不沿软链接改包外文件。根目录已有与主 desktop 的 `Icon` 同名的 PNG / XPM 时不覆盖；否则先复制包内同名 PNG，没有 PNG 时再把对应 SVG 转成 256 × 256 的 PNG，并保留原 SVG。转换工具按 `rsvg-convert`、`magick`、`convert` 的顺序选择，Ubuntu 项目可在应用依赖中安装 `librsvg2-bin`；只有实际转换时才需要，不修改统一基础包，也不在本入口安装软件。工具不可用或转换失败则立即退出。`linuxdeploy/package_appimage.sh` 在原封装命令前调用它。不添加 `--no-check-permissions`。上游变更、已有 `.DirIcon` 的回退边界及用途见 [appimagetool 图标检查与 SVG 兼容处理](../Docs/appimagetool-icon-compatibility.md)。
- `appimage/prepare_quick_sharun_diricon.sh` 接收一个 AppDir，专用于 `quick-sharun` 封装前控制 SquashFS 元数据 sidecar 体积。拒绝空路径、根目录和无效目录；`.DirIcon` 不存在或解析后体积不超过 `98304` 字节（96 KiB）时直接返回，保留 `AppDir` 内原有图标文件与小图标不变。超过阈值时使用环境已有 `magick` 或 `convert`，按先真彩色 `256x256>` `PNG32`、再 `256x256>` / `192x192>` / `128x128>` `PNG8` 的顺序压缩至 `98304` 字节以内并原子替换 `.DirIcon`。本入口不自行安装软件包；`.github/actions/build-anylinux` 的统一 `quick-sharun` 包装入口仅在命中超大 `.DirIcon` 且缺少转换工具时通过 `arch/install_packages.sh` 按需安装 `imagemagick`。原理与边界见 [quick-sharun 说明](../Docs/packaging-cases/quick-sharun.md)。
- `build/save_appimage_version.sh` 接收最终 AppImage 路径、版本号和 `version.txt` 路径。先确认产物存在且非空，将该 AppImage 文件的权限统一为 `0755` 后再写入版本；权限设置失败时直接退出，不写入版本。不写 SHA-256，也不打印成功提示。已经分开做产物校验和成功提示的应用不要改成这个入口。

这两个入口只统一调用方指定的最终 AppImage 文件权限，包内文件继续由原有打包流程处理。现有 13 份构建模板均已调用对应入口，使用这些模板新生成的脚本和既有调用方都会在下次构建时自动继承该权限规则。

## 2026-09-23 自根目录原样迁入

以下原文来自当时根目录 `PENDING_AI_TASKS.md` 的「后续处理原则」，未改写。

1. 等 AI 有足够额度后再统一继续，不在额度不足或上下文不完整时逐项试错。
2. 开始修改前先一次性读完整相关代码、README、workflow、公共函数和历史问题记录，确认稳定基线、未验证项和禁止重复的失败方向。
3. Wine 的后续修复必须以真实构建产物和实机功能验证为准；构建成功、静态检查通过或代码看起来合理都不能替代实机结论。详见 [wine/README.md](../wine/README.md)。
4. 公共函数审计应一次覆盖公共实现和所有相关调用方；确认完整 diff 后再修改，避免反复小提交和依赖 GitHub Actions 失败结果试错。
