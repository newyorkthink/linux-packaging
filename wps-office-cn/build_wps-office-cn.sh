#!/usr/bin/env bash

# 命令失败、用了没定义的变量，或管道里任一命令失败，就退出。
set -Eeuo pipefail

# 切到脚本所在目录，后面的 AppDir 和 dist 都写在这里。
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# 清掉上次的打包目录。
"$SCRIPT_DIR/../Common/build/prepare_x86_64_workspace.sh" "$SCRIPT_DIR" --skip-create AppDir dist work

# 打包工具。GTK、输入法不要塞进这一行。
"$SCRIPT_DIR/../Common/arch/install_packages.sh" --base
# 安装 AUR 软件包及运行依赖。
"$SCRIPT_DIR/../Common/arch/install_packages.sh" wps-office-cn wps-office-mui-zh-cn fontconfig freetype2 libxrender libxext libx11 libxcb libxkbcommon libxkbcommon-x11 glu sdl2 libpulse libxss libxslt libjpeg-turbo shared-mime-info xdg-utils cups gtk3 nss xorg-server-xvfb xorg-xauth

# 本程序专属处理：核实 AUR 已安装国内版主程序、简体中文 MUI 及 WPS 自编译 Qt 的 fcitx 输入模块。
OFFICE_SRC=/usr/lib/office6
OFFICE="$SCRIPT_DIR/AppDir/opt/kingsoft/wps-office/office6"
[[ -x "$OFFICE_SRC/wps" ]] || { echo '未安装 wps-office-cn 主程序。' >&2; exit 1; }
[[ -d "$OFFICE_SRC/mui/zh_CN" ]] || { echo '未安装简体中文 MUI。' >&2; exit 1; }
FCITX_PLUGIN="$OFFICE_SRC/qt/plugins/platforminputcontexts/libfcitxplatforminputcontextplugin.so"
[[ -s "$FCITX_PLUGIN" ]] || { echo 'WPS 自带的 fcitx 输入模块不存在。' >&2; exit 1; }

# 本程序专属处理：准备桌面入口与最大尺寸图标，移除会阻断 Rofi 启动的 TryExec 和 DBusActivatable。
install -Dm0644 /usr/share/applications/wps-office-wps.desktop work/wps-office-cn.desktop
mapfile -t ICONS < <(find /usr/share/icons/hicolor -type f -path '*/apps/*wpsmain.png' | sort -V)
(( ${#ICONS[@]} > 0 )) || { echo 'WPS 官方图标不存在。' >&2; exit 1; }
install -Dm0644 "${ICONS[-1]}" work/wps-office-cn.png
sed -i -e 's|^Exec=.*|Exec=wps %F|' -e 's|^Icon=.*|Icon=wps-office-cn|' -e '/^TryExec=/d' -e '/^DBusActivatable=/d' work/wps-office-cn.desktop

# 把当前机器架构传给 quick-sharun。
export ARCH=x86_64
# 成品里的应用名。
export APPNAME="WPS Office CN"
# 包里的真实程序名。
export MAIN_BIN="wps"
# 使用准备好的官方图标。
export ICON="$SCRIPT_DIR/work/wps-office-cn.png"
# 使用准备好的桌面入口文件。
export DESKTOP="$SCRIPT_DIR/work/wps-office-cn.desktop"
# 把 AppImage 写到脚本目录下的 dist。
export OUTPATH="$SCRIPT_DIR/dist"
# 固定最终 AppImage 的文件名。
export OUTNAME="wps.AppImage"
# 本程序专属处理：保留符号不剥离，并将 AUR 改写的 /usr/lib/office6 与官方路径统一映射到包内 office6。
export NO_STRIP=1
export PATH_MAPPING='
/usr/lib/office6:${SHARUN_DIR}/opt/kingsoft/wps-office/office6
/opt/kingsoft/wps-office/office6:${SHARUN_DIR}/opt/kingsoft/wps-office/office6
'

# 读取本次打包使用的版本。
VERSION="$("$SCRIPT_DIR/../Common/build/read_app_version.sh" pacman "wps-office-cn")"
export VERSION

# 本程序专属处理：先基于 /usr/lib/office6 收集共享库与自编译 Qt 插件依赖，避免主程序被 quick-sharun 挪入 shared/bin。
LD_LIBRARY_PATH="$OFFICE_SRC${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" quick-sharun "$OFFICE_SRC/wps" "$OFFICE_SRC/et" "$OFFICE_SRC/wpp" "$OFFICE_SRC/wpspdf" "$OFFICE_SRC/qt/plugins/platforms/libqxcb.so" "$FCITX_PLUGIN"

# 本程序专属处理：将未改动的完整 office6 原样复制到 AppDir/opt/kingsoft/wps-office/office6，并核对主程序与中文 MUI。
rm -rf -- "$OFFICE"
mkdir -p -- "$(dirname -- "$OFFICE")"
cp -a -- "$OFFICE_SRC" "$OFFICE"
cmp -s "$OFFICE_SRC/wps" "$OFFICE/wps" || { echo 'office6/wps 没有原样进入成品。' >&2; exit 1; }
[[ -d "$OFFICE/mui/zh_CN" ]] || { echo '成品缺少简体中文界面。' >&2; exit 1; }

# 本程序专属处理：补入 libqxcb 所需的 XKB 共享库到 office6，避免从外部启动器启动时丢失依赖。
for _soname in libxkbcommon-x11.so.0 libxkbcommon.so.0 libxcb-xkb.so.1; do
  if find "$OFFICE" -name "$_soname" -print -quit | grep -q .; then
    continue
  fi
  _src="$(find /usr/lib /usr/lib64 -name "$_soname" -print -quit 2>/dev/null || true)"
  [[ -n "$_src" ]] || { echo "构建机没有 ${_soname}，无法打进 WPS。" >&2; exit 1; }
  find "$(dirname -- "$_src")" -maxdepth 1 -name "${_soname%%.so*}.so*" -exec cp -a {} "$OFFICE/" \;
  find "$OFFICE" -name "$_soname" -print -quit | grep -q . || { echo "未能放入 ${_soname}。" >&2; exit 1; }
done
unset _soname _src

# 本程序专属处理：覆写四个官方启动脚本，将 gInstallPath 改为包内相对路径并注入中文语言、Rofi 兼容与隔离库路径逻辑。
for launcher in wps et wpp wpspdf; do
  install -Dm0755 "/usr/bin/$launcher" "AppDir/bin/$launcher"
  head -n 1 "AppDir/bin/$launcher" | grep -q 'sh' || { echo "官方入口不是脚本：$launcher" >&2; exit 1; }
  if grep -Fq '${gInstallPath}/office6/' "AppDir/bin/$launcher"; then
    office_rel='../opt/kingsoft/wps-office'
  else
    office_rel='../opt/kingsoft/wps-office/office6'
  fi
  sed -i -e 's| *> */dev/null 2>&1||g' -e "s|^[[:space:]]*gInstallPath=.*|gInstallPath=\"\$(CDPATH= cd -- \"\$(dirname -- \"\$0\")/$office_rel\" \\&\\& pwd)\"|" "AppDir/bin/$launcher"
  grep -Fq "$office_rel" "AppDir/bin/$launcher" || { echo "未能改写安装目录：$launcher" >&2; exit 1; }
  # WPS 12 在英文系统上认 LANGUAGE，不认 LANG。
  # Rofi 会带上 GIO_LAUNCHED_DESKTOP_FILE，WPS 见到就马上退出。
  # 从 i3 启动时，上级的 SHARUN_DIR 还在。钩子若拿它当本包目录，会把 WPS 自己的库丢掉。
  # 这里按脚本自己的路径算本包目录，并在真正启动前清掉其他 AppImage 的库路径。
  sed -i '1a export LANGUAGE=zh_CN\
unset GIO_LAUNCHED_DESKTOP_FILE\
_wps_fix_env() {\
  _root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd) || return 0\
  _clean=""\
  _oldifs=$IFS\
  IFS=:\
  for _dir in $LD_LIBRARY_PATH; do\
    case "$_dir" in\
      "") ;;\
      "$_root"|"$_root"/*) _clean="${_clean:+$_clean:}$_dir" ;;\
      *".mount_"*) ;;\
      *) _clean="${_clean:+$_clean:}$_dir" ;;\
    esac\
  done\
  IFS=$_oldifs\
  export LD_LIBRARY_PATH="$_root/opt/kingsoft/wps-office/office6${_clean:+:$_clean}"\
  export QT_PLUGIN_PATH="$_root/opt/kingsoft/wps-office/office6/qt/plugins"\
  export QT_QPA_PLATFORM_PLUGIN_PATH="$_root/opt/kingsoft/wps-office/office6/qt/plugins/platforms"\
  unset _clean _oldifs _dir _root\
}' "AppDir/bin/$launcher"
  # 只加在真正启动的那一行。存在性检查里的同一段路径不能改，否则会误报 wpsoffice 不存在。
  sed -i '/\[/! s|\${gInstallPath}/office6/\${gApp}|_wps_fix_env; ${gInstallPath}/office6/${gApp}|g' "AppDir/bin/$launcher"
  grep -Fq 'export LANGUAGE=zh_CN' "AppDir/bin/$launcher" || { echo "未能写入界面语言：$launcher" >&2; exit 1; }
  grep -Fq '_wps_fix_env; ${gInstallPath}/office6/${gApp}' "AppDir/bin/$launcher" || { echo "未能在启动前修正库路径：$launcher" >&2; exit 1; }
  grep -Fq 'unset GIO_LAUNCHED_DESKTOP_FILE' "AppDir/bin/$launcher" || { echo "未能去掉桌面启动标记：$launcher" >&2; exit 1; }
  # mawk 会把 awk -F= 里的 -F= 当成文件名。改成 gawk 和 mawk 都能认的写法。
  sed -i 's/awk -F=/awk -F "="/g' "AppDir/bin/$launcher"
done

# 本程序专属处理：经公共 GitHub 入口获取 6 个缺失符号字体并放进包内字体目录。
"$SCRIPT_DIR/../Common/github/download_default_branch_source.sh" iykrichie/wps-office-19-missing-fonts-on-Linux work/wps-fonts.tar.gz >/dev/null
"$SCRIPT_DIR/../Common/archive/extract_archive.sh" work/wps-fonts.tar.gz work/wps-fonts
mkdir -p AppDir/share/fonts/wps
for font in symbol.ttf wingding.ttf WINGDNG2.ttf WINGDNG3.ttf WEBDINGS.TTF mtextra.ttf; do
  found="$(find work/wps-fonts -type f -name "$font" -print -quit)"
  [[ -n "$found" && -s "$found" ]] || { echo "缺少 WPS 符号字体：$font" >&2; exit 1; }
  install -Dm0644 "$found" "AppDir/share/fonts/wps/$font"
done
for font in symbol.ttf wingding.ttf WINGDNG2.ttf WINGDNG3.ttf WEBDINGS.TTF mtextra.ttf; do
  [[ -s "AppDir/share/fonts/wps/$font" ]] || { echo "符号字体没有进入 AppDir：$font" >&2; exit 1; }
done

# 本程序专属处理：写入 office6 运行环境与 LANGUAGE=zh_CN，不设置 LANG/LC_ALL/LOCPATH。
cat >> AppDir/.env <<'ENV'
SHARUN_EXTRA_LIBRARY_PATH=${SHARUN_DIR}/opt/kingsoft/wps-office/office6:${SHARUN_EXTRA_LIBRARY_PATH}
SHARUN_WORKING_DIR=${SHARUN_DIR}/opt/kingsoft/wps-office/office6
SHARUN_ALLOW_QT_PLUGIN_PATH=1
QT_PLUGIN_PATH=${SHARUN_DIR}/opt/kingsoft/wps-office/office6/qt/plugins
QT_QPA_PLATFORM_PLUGIN_PATH=${SHARUN_DIR}/opt/kingsoft/wps-office/office6/qt/plugins/platforms
LANGUAGE=zh_CN
ENV

# 本程序专属处理：启动钩子注册包内符号字体并保留宿主字体配置。
cat > AppDir/bin/20-wps-fonts.hook <<'HOOK'
_conf="${XDG_CACHE_HOME:-$HOME/.cache}/wps-office-cn-fonts.conf"
if mkdir -p "${_conf%/*}" 2>/dev/null && cat > "$_conf" <<EOF
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "fonts.dtd">
<fontconfig>
  <include ignore_missing="yes">/etc/fonts/fonts.conf</include>
  <dir>${SHARUN_DIR}/share/fonts/wps</dir>
</fontconfig>
EOF
then
  export FONTCONFIG_FILE="$_conf"
fi
HOOK

# 本程序专属处理：启动钩子清理 GIO_LAUNCHED_DESKTOP_FILE 并将 WPS 界面语言配置固定为简体中文。
cat > AppDir/bin/15-wps-language.hook <<'HOOK'
export LANGUAGE=zh_CN
unset GIO_LAUNCHED_DESKTOP_FILE
_conf="${XDG_CONFIG_HOME:-$HOME/.config}/Kingsoft/Office.conf"
mkdir -p "${_conf%/*}" 2>/dev/null || true
if [ ! -f "$_conf" ]; then
  cat > "$_conf" <<'EOF'
[General]
languages=zh_CN

[6.0]
common\DefaultLanguage=2052
common\Local\UILanguage=2052
EOF
else
  grep -q '^languages=' "$_conf" \
    && sed -i 's/^languages=.*/languages=zh_CN/' "$_conf" \
    || printf '\n[General]\nlanguages=zh_CN\n' >> "$_conf"
  grep -q '\\UILanguage=' "$_conf" \
    && sed -i 's/\\UILanguage=.*/\\UILanguage=2052/' "$_conf" \
    || printf '[6.0]\ncommon\\DefaultLanguage=2052\ncommon\\Local\\UILanguage=2052\n' >> "$_conf"
fi
HOOK

# 把 AppDir 打成 AppImage。
quick-sharun --make-appimage

# 本程序专属处理：执行 20 秒公共隔离图形启动检查，防止主程序异常秒退。
chmod 0755 "$SCRIPT_DIR/dist/wps.AppImage"
"$SCRIPT_DIR/../Common/gui/check_appimage_gui.sh" "$SCRIPT_DIR/dist/wps.AppImage" 20 "$SCRIPT_DIR/work/gui-smoke" timeout-dbus-xvfb timeout-only 'error while loading shared libraries|cannot open shared object file|symbol lookup error|Could not load the Qt platform plugin|Segmentation fault|core dumped|does not exist' ''

# 打包成功后用公共脚本记下版本。
"$SCRIPT_DIR/../Common/build/save_appimage_version.sh" "dist/wps.AppImage" "$VERSION" dist/version.txt
