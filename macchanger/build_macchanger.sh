#!/usr/bin/env bash

############# 初始化脚本 #############

# 启用严格模式，在命令执行失败、引用未定义变量或管道执行失败时退出。
set -Eeuo pipefail

# 获取脚本所在目录的绝对路径。
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

############# 准备构建目录 #############

# 设置构建路径，并清理、重建当前应用的 source、AppDir 和 dist 目录。
source "$SCRIPT_DIR/../Common/linuxdeploy/prepare_build_workspace.sh" "$SCRIPT_DIR" "macchanger"

############# 准备构建环境 #############

# 安装构建工具和应用所需的依赖包。
"$SCRIPT_DIR/../Common/apt/install_packages.sh" librsvg2-bin

############# 下载打包工具 #############

# 下载并校验打包工具及所需插件，随后加载构建环境配置。
source "$SCRIPT_DIR/../Common/linuxdeploy/prepare_linuxdeploy_tools.sh" "$TOOLS_DIR" "" "$INTERMEDIATE_APPIMAGE" "$RUNTIME_FILE"

############ 初始化 AppDir #############

# 首次运行 linuxdeploy，创建 AppDir 的基础目录。
"$SCRIPT_DIR/../Common/linuxdeploy/initialize_appdir.sh" "$APPDIR" "$TOOLS_DIR/linuxdeploy"

############ 下载并准备应用 #############

# 本程序专属处理：通过公共入口校验 Kali Rolling 签名索引，下载当前 amd64 DEB 并记录来源版本。
VERSION="$("$SCRIPT_DIR/../Common/download/download_apt_repository_deb.sh" "https://http.kali.org/kali" kali-rolling main macchanger amd64 "https://archive.kali.org/archive-keyring.gpg" "$SOURCE_DIR/macchanger.deb" "$SOURCE_DIR/macchanger.version")"

# 本程序专属处理：将 Kali DEB 按原有目录布局解包到 AppDir。
"$SCRIPT_DIR/../Common/archive/extract_archive.sh" "$SOURCE_DIR/macchanger.deb" "$APPDIR"

# 本程序专属处理：从 AppDir 删除原生安装包的自动改址钩子和日志配置。
rm -f -- "$APPDIR/etc/default/macchanger" "$APPDIR/etc/logrotate.d/macchanger" "$APPDIR/etc/macchanger/ifupdown.sh" "$APPDIR/etc/network/if-pre-up.d/macchanger" "$APPDIR/etc/network/if-post-down.d/macchanger"

# 本程序专属处理：确认两份非空厂商表随软件包解出。
if [[ ! -s "$APPDIR/usr/share/macchanger/OUI.list" || ! -s "$APPDIR/usr/share/macchanger/wireless.list" ]]; then
  echo "错误：macchanger 软件包缺少厂商表。" >&2
  exit 1
fi

# 本程序专属处理：仅等长替换两个完整厂商表路径，保留 ELF 内的偏移。
python3 - "$APPDIR/usr/bin/macchanger" <<'PY'
import sys
from pathlib import Path

executable = Path(sys.argv[1])
data = executable.read_bytes()
if not data.startswith(b"\x7fELF"):
    raise SystemExit("错误：macchanger 主程序不是 ELF 文件。")

for filename in (b"OUI.list", b"wireless.list"):
    original = b"/usr/share/macchanger/" + filename + b"\0"
    relative = b"./../share/macchanger/" + filename + b"\0"
    if len(original) != len(relative) or data.count(original) != 1:
        raise SystemExit(f"错误：无法重定位 {filename.decode('ascii')} 的路径。")
    data = data.replace(original, relative, 1)

executable.write_bytes(data)
PY

########## 准备桌面资源和运行库 #########

# 本程序专属处理：通过公共入口取得 Kali 网卡图标，保留原 SVG 并转换封装用 PNG。
mkdir -p "$APPDIR/usr/share/applications" "$APPDIR/usr/share/icons/hicolor/256x256/apps"
"$SCRIPT_DIR/../Common/download/download_file.sh" "https://www.kali.org/tools/macchanger/images/macchanger-logo.svg" "$APPDIR/usr/share/doc/macchanger/macchanger.svg"
rsvg-convert -w 256 -h 256 "$APPDIR/usr/share/doc/macchanger/macchanger.svg" -o "$APPDIR/usr/share/icons/hicolor/256x256/apps/macchanger.png"

# 本程序专属处理：补齐 DEB 版权文件引用的 GPL 第三版许可证正文。
install -Dm644 /usr/share/common-licenses/GPL-3 "$APPDIR/usr/share/common-licenses/GPL-3"

# 本程序专属处理：为命令行工具提供带图标的终端入口。
cat > "$APPDIR/usr/share/applications/macchanger.desktop" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=GNU MAC Changer
Exec=macchanger --help
Icon=macchanger
Terminal=true
Categories=Network;Utility;
DESKTOP

############# 准备 AppRun ##############

# 在 AppDir 根目录创建完整的 AppRun 启动脚本。
cat > "$APPDIR/AppRun" <<'APPRUN'
#!/usr/bin/env bash

# 启用严格模式，在命令执行失败、引用未定义变量或管道执行失败时退出。
set -Eeuo pipefail

# 获取脚本所在目录的绝对路径。
HERE="$(dirname "$(readlink -f "${0}")")"

# 设置程序、运行库和共享数据的搜索路径。
export PATH="$HERE/usr/bin${PATH:+:$PATH}"
export LD_LIBRARY_PATH="$HERE/usr/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export XDG_DATA_DIRS="$HERE/usr/share${XDG_DATA_DIRS:+:$XDG_DATA_DIRS}"

# 本程序专属处理：从包内 usr/bin 启动，使厂商表相对路径指向包内数据。
cd -- "$HERE/usr/bin"

# 启动包内程序，并保留传入的命令行参数。
exec "$HERE/usr/bin/macchanger" "$@"
APPRUN

# 为启动脚本添加执行权限。
chmod +x "$APPDIR/AppRun"

############### 核心打包 ###############

# 再次运行 linuxdeploy，部署运行资源并生成中间 AppImage。
export ARCH=x86_64; linuxdeploy --appdir AppDir --output appimage

############### 整理产物 ###############

# 封装最终 AppImage，成功后输出 SHA-256 校验值并保存版本号。
"$SCRIPT_DIR/../Common/linuxdeploy/package_appimage.sh" "$APPIMAGETOOL" "$APPDIR" "$OUTFILE" "$RUNTIME_FILE" "$VERSION"
