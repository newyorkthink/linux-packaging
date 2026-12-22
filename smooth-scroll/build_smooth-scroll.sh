#!/usr/bin/env bash

############# 初始化脚本 #############

# 启用严格模式，在命令执行失败、引用未定义变量或管道执行失败时退出。
set -Eeuo pipefail

# 获取脚本所在目录的绝对路径。
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

############# 准备构建目录 #############

# 设置构建路径，并清理、重建当前应用的 source、AppDir 和 dist 目录。
source "$SCRIPT_DIR/../Common/linuxdeploy/prepare_build_workspace.sh" "$SCRIPT_DIR" "smooth-scroll"

############# 准备构建环境 #############

# 安装构建工具和应用所需的依赖包。
"$SCRIPT_DIR/../Common/apt/install_packages.sh" libevdev2 libfmt9 libudev1 librsvg2-bin

############# 下载打包工具 #############

# 下载并校验打包工具及所需插件，随后加载构建环境配置。
source "$SCRIPT_DIR/../Common/linuxdeploy/prepare_linuxdeploy_tools.sh" "$TOOLS_DIR" "" "$INTERMEDIATE_APPIMAGE" "$RUNTIME_FILE"

############ 初始化 AppDir #############

# 首次运行 linuxdeploy，创建 AppDir 的基础目录。
"$SCRIPT_DIR/../Common/linuxdeploy/initialize_appdir.sh" "$APPDIR" "$TOOLS_DIR/linuxdeploy"

############ 下载并准备应用 #############

# 本程序专属处理：下载并校验上游为 Ubuntu 24.04 发布的 amd64 DEB，返回版本号。
VERSION="$("$SCRIPT_DIR/../Common/github/download_latest_stable_release_asset.sh" "Wayne6530/smooth-scroll-linux" "smooth-scroll-{version}-ubuntu24.04_amd64.deb" "$SOURCE_DIR/smooth-scroll.deb" smooth-scroll amd64)"

# 本程序专属处理：按原布局解包，避免安装脚本在构建环境中启用并启动系统服务。
"$SCRIPT_DIR/../Common/archive/extract_archive.sh" "$SOURCE_DIR/smooth-scroll.deb" "$APPDIR"

# 本程序专属处理：确认解包后的主程序与默认配置文件存在。
[[ -f "$APPDIR/usr/bin/smooth-scroll" && -f "$APPDIR/etc/smooth-scroll/smooth-scroll.toml" ]] || {
  echo "错误：Smooth Scroll DEB 缺少主程序或默认配置文件。" >&2
  exit 1
}

########## 准备桌面资源和运行库 #########

# 本程序专属处理：从同一版本的上游源码取得官方 SVG 图标。
"$SCRIPT_DIR/../Common/github/download_repository_file.sh" "Wayne6530/smooth-scroll-linux" "v$VERSION" "web/favicon.svg" "$APPDIR/usr/share/icons/hicolor/scalable/apps/smooth-scroll.svg"

# 本程序专属处理：保留同一版本的上游许可证。
"$SCRIPT_DIR/../Common/github/download_repository_file.sh" "Wayne6530/smooth-scroll-linux" "v$VERSION" "LICENSE.txt" "$APPDIR/usr/share/doc/smooth-scroll/LICENSE.txt"

# 本程序专属处理：为缺少桌面入口的命令行程序准备应用目录。
mkdir -p "$APPDIR/usr/share/applications"

# 本程序专属处理：在终端中运行 Smooth Scroll，使用上游图标。
cat > "$APPDIR/usr/share/applications/smooth-scroll.desktop" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=Smooth Scroll
Exec=smooth-scroll
Icon=smooth-scroll
Terminal=true
Categories=Utility;
DESKTOP

############# 准备 AppRun ##############

# 在 AppDir 根目录创建完整的 AppRun 启动脚本。
cat > "$APPDIR/AppRun" <<'APPRUN'
#!/usr/bin/env bash

# 启用严格模式，在命令执行失败、引用未定义变量或管道执行失败时退出。
set -Eeuo pipefail

# 获取脚本所在目录的绝对路径。
HERE="$(dirname "$(readlink -f "${0}")")"

# 本程序专属处理：在导出包内库路径前，仅于无参数或仅指定合法日志级别时选择默认配置。
if (( $# == 0 )) || { (( $# == 2 )) && [[ "$1" == --log-level ]] && [[ "$2" =~ ^(debug|info|warn|error|critical|off)$ ]]; }; then
  # 本程序专属处理：普通启动时使用当前用户身份。
  AS_USER=()
  if (( EUID == 0 )) && [[ -n "${SUDO_USER:-}" && "$SUDO_USER" != root ]]; then
    # 本程序专属处理：补充 sbin 目录后定位宿主机 runuser。
    RUNUSER_BIN="$(PATH="$PATH:/usr/sbin:/sbin" command -v runuser || true)"
    [[ -n "$RUNUSER_BIN" ]] || {
      echo "错误：未找到宿主机 runuser，无法以 $SUDO_USER 身份初始化配置。" >&2
      exit 1
    }
    # 本程序专属处理：使用调用 sudo 的普通用户身份处理配置。
    AS_USER=("$RUNUSER_BIN" -u "$SUDO_USER" --)
  fi

  # 本程序专属处理：由目标用户按需创建配置文件并返回路径。
  CONFIG_FILE="$("${AS_USER[@]}" sh -ec '
    # 本程序专属处理：使用目标用户的主目录。
    file="${HOME:?}/.config/smooth-scroll/smooth-scroll.toml"
    if [ ! -e "$file" ] && [ ! -L "$file" ]; then
      # 本程序专属处理：首次启动时创建配置目录。
      dir="${file%/*}"
      mkdir -p -- "$dir"
      # 本程序专属处理：先写入同目录临时文件，避免写入中断留下残缺配置。
      tmp="$(mktemp "$dir/.smooth-scroll.toml.XXXXXX")"
      trap "rm -f -- \"\$tmp\"" EXIT
      cat > "$tmp"
      # 本程序专属处理：优先原子硬链接无覆盖落盘，不支持硬链接时回退防覆盖写入。
      if ! ln -- "$tmp" "$file" 2>/dev/null; then
        if [ ! -e "$file" ] && [ ! -L "$file" ]; then
          if ( set -C; : > "$file" ) 2>/dev/null; then
            cat < "$tmp" > "$file"
          else
            [ -e "$file" ] || [ -L "$file" ]
          fi
        fi
      fi
      # 本程序专属处理：清理临时文件并移除退出清理钩子。
      rm -f -- "$tmp"
      trap - EXIT
    fi
    # 本程序专属处理：返回配置文件路径。
    printf "%s\n" "$file"
  ' < "$HERE/etc/smooth-scroll/smooth-scroll.toml")"

  # 本程序专属处理：在原有参数前加载目标用户的配置文件。
  set -- -c "$CONFIG_FILE" "$@"
fi

# 设置程序、运行库和共享数据的搜索路径。
export PATH="$HERE/usr/bin${PATH:+:$PATH}"
export LD_LIBRARY_PATH="$HERE/usr/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export XDG_DATA_DIRS="$HERE/usr/share${XDG_DATA_DIRS:+:$XDG_DATA_DIRS}"

# 启动包内程序，并保留传入的命令行参数。
exec "$HERE/usr/bin/smooth-scroll" "$@"
APPRUN

# 为启动脚本添加执行权限。
chmod +x "$APPDIR/AppRun"

############### 核心打包 ###############

# 再次运行 linuxdeploy，部署运行资源并生成中间 AppImage。
export ARCH=x86_64; linuxdeploy --appdir AppDir --output appimage

############### 整理产物 ###############

# 封装最终 AppImage，成功后输出 SHA-256 校验值并保存版本号。
"$SCRIPT_DIR/../Common/linuxdeploy/package_appimage.sh" "$APPIMAGETOOL" "$APPDIR" "$OUTFILE" "$RUNTIME_FILE" "$VERSION"
