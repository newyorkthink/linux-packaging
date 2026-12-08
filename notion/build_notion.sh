#!/usr/bin/env bash

# 命令失败、用了没定义的变量，或管道里任一命令失败，就退出。
set -Eeuo pipefail

# 切到脚本所在目录，后面的 AppDir 和 dist 都写在这里。
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# 打包工具。GTK、输入法不要塞进这一行。
"$SCRIPT_DIR/../Common/arch/install_packages.sh" --base
# 本程序专属处理：安装 OSTree 拉取工具、运行依赖及输入法模块。
"$SCRIPT_DIR/../Common/arch/install_packages.sh" ostree gtk3 nss cups alsa-lib at-spi2-core libxkbcommon libxkbcommon-x11 libnotify libsecret libayatana-appindicator pipewire libxtst libxss ibus fcitx5-gtk

# 清掉上次的打包目录。
"$SCRIPT_DIR/../Common/build/prepare_x86_64_workspace.sh" "$SCRIPT_DIR" --skip-create AppDir dist work
mkdir -p AppDir/shared/bin work

# 本程序专属处理：固定 Flatpak 检出后 Electron 程序目录的封装目标路径。
APP_ROOT="$SCRIPT_DIR/AppDir/shared/bin"

# 本程序专属处理：通过公共 Flatpak OSTree 入口验签拉取并检出官方应用。
"$SCRIPT_DIR/../Common/download/download_flatpak_ostree.sh" "https://app.linux-packages.notion.com/notion.flatpakrepo" "com.notion.app.desktop.notion" "x86_64" "stable" "work/checkout"

# 本程序专属处理：定位官方 Flatpak 检出结果中的资源目录与主程序目录。
NOTION_FILES="$SCRIPT_DIR/work/checkout/files"
NOTION_APP_DIR="$NOTION_FILES/lib/com.notion.app.desktop.notion"

# 本程序专属处理：从官方 app.asar 的 package.json 动态读取本次版本。
python3 - "$NOTION_APP_DIR/resources/app.asar" work/source-version.txt << 'PY'
import json
import struct
import sys
from pathlib import Path

asar_path = Path(sys.argv[1])
version_out = Path(sys.argv[2])

with asar_path.open("rb") as f:
    hdr = f.read(16)
    _, hdr_size_field, _, json_len = struct.unpack("<IIII", hdr)
    tree = json.loads(f.read(json_len).decode("utf-8"))
    info = tree["files"]["package.json"]
    f.seek(8 + hdr_size_field + int(info["offset"]))
    pkg = json.loads(f.read(int(info["size"])).decode("utf-8"))

version = str(pkg.get("version") or "").strip()
if not version:
    raise SystemExit("错误：无法从 Notion app.asar 的 package.json 读取版本号。")
version_out.write_text(version + "\n", encoding="utf-8")
PY

# 本程序专属处理：复制官方 Linux 程序目录并移除沙盒辅助文件。
cp -a "$NOTION_APP_DIR/." "$APP_ROOT/"
rm -f -- "$APP_ROOT/chrome-sandbox"

# 本程序专属处理：保留官方桌面入口与 512x512 PNG 图标，并适配 AppImage 入口名称。
cp -a "$NOTION_FILES/share/applications/com.notion.app.desktop.notion.desktop" work/notion.desktop
cp -a "$NOTION_FILES/share/icons/hicolor/512x512/apps/com.notion.app.desktop.notion.png" work/notion.png
sed -i 's|^Exec=.*|Exec=Notion %U|' work/notion.desktop
sed -i 's|^Icon=.*|Icon=notion|' work/notion.desktop
if ! grep -q '^StartupWMClass=' work/notion.desktop; then
  printf 'StartupWMClass=Notion\n' >> work/notion.desktop
fi

# 把当前机器架构传给 quick-sharun。
export ARCH="$(uname -m)"
# 成品里的应用名。
export APPNAME="Notion"
# 包里的真实程序名。
export MAIN_BIN="Notion"
# 让窗口对上 desktop 里的 StartupWMClass。
export STARTUPWMCLASS="Notion"
# 本程序专属处理：使用本次官方 Flatpak 提取的图标。
export ICON="$SCRIPT_DIR/work/notion.png"
# 本程序专属处理：使用本次官方 Flatpak 提取并适配的桌面入口文件。
export DESKTOP="$SCRIPT_DIR/work/notion.desktop"
# 把 AppImage 写到脚本目录下的 dist。
export OUTPATH="$SCRIPT_DIR/dist"
# 固定最终 AppImage 的文件名。
export OUTNAME="notion.AppImage"
# 这是 GTK 3 程序。输入模块由 quick-sharun 自己收集。
export DEPLOY_GTK=1
# 本程序专属处理：保留符号并关闭运行跟踪扫描。
export NO_STRIP=1
export STRACE_MODE=0

# 读取本次打包使用的版本。
VERSION="$("$SCRIPT_DIR/../Common/build/read_app_version.sh" text work/source-version.txt)"
# 本程序专属处理：向打包工具传入本次实际版本。
export VERSION

# 收集程序及其运行依赖。
# 本程序专属处理：保留辅助程序及原生 .node 模块所需的动态库。
LD_LIBRARY_PATH="$APP_ROOT${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" quick-sharun "$APP_ROOT/Notion" "$APP_ROOT/audio_proxy" "$APP_ROOT/chrome_crashpad_handler" "$APP_ROOT/resources/notion-meeting-notes-host" /usr/lib/libnotify.so.4 /usr/lib/libsecret-1.so.0 /usr/lib/libayatana-appindicator3.so.1 /usr/lib/libpipewire-0.3.so.0 /usr/lib/libxkbcommon-x11.so.0

# 在包里生成中文 locale，运行时不依赖用户机器是否生成过。
mkdir -p AppDir/lib/locale
localedef --no-archive -i zh_CN -f UTF-8 AppDir/lib/locale/zh_CN.utf8
cat >> AppDir/.env <<'ENV'
LANG=zh_CN.UTF-8
LANGUAGE=zh_CN:zh
LC_MESSAGES=zh_CN.UTF-8
LOCPATH=${SHARUN_DIR}/lib/locale
ENV

# 本程序专属处理：保留 Electron 相邻库目录和工作目录。
cat >> AppDir/.env <<'ENV'
SHARUN_EXTRA_LIBRARY_PATH=${SHARUN_DIR}/shared/bin:${SHARUN_EXTRA_LIBRARY_PATH}
SHARUN_WORKING_DIR=${SHARUN_DIR}/shared/bin
ENV

# 本程序专属处理：AppImage 环境下禁用 Chromium setuid sandbox。
cat > AppDir/bin/90-notion-arguments.hook <<'HOOK'
set -- --no-sandbox "$@"
HOOK

# 本仓库兼容处理：启动时注册 notion://、notion-agents://。包内 desktop 不会进入宿主 applications 目录。
bash "$SCRIPT_DIR/../Common/desktop/write_scheme_hook.sh" --output "$SCRIPT_DIR/AppDir/bin/20-notion-protocol.hook" --desktop-file notion.desktop --name Notion --comment "Notion" --icon notion --wm-class Notion --categories "Office;" --scheme notion --scheme notion-agents --mime-extra "text/markdown" --mime-extra "text/x-r-markdown"

# 本程序专属处理：保留 Electron 启动入口与相邻资源的相对路径。
for item in "$APP_ROOT"/*; do
    name="${item##*/}"
    [[ "$name" == Notion || -e "AppDir/bin/$name" || -L "AppDir/bin/$name" ]] && continue
    ln -s "../shared/bin/$name" "AppDir/bin/$name"
done

# 把 AppDir 打成 AppImage。
quick-sharun --make-appimage

# 打包成功后用公共脚本记下版本。
"$SCRIPT_DIR/../Common/build/save_appimage_version.sh" "dist/notion.AppImage" "$VERSION" dist/version.txt
