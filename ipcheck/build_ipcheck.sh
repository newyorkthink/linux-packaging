#!/usr/bin/env bash

############# 初始化脚本 #############

# 启用严格模式，在命令执行失败、引用未定义变量或管道执行失败时退出。
set -Eeuo pipefail

# 获取脚本所在目录的绝对路径。
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

############# 准备构建目录 #############

# 设置构建路径，并清理、重建当前应用的 source、AppDir 和 dist 目录。
source "$SCRIPT_DIR/../Common/linuxdeploy/prepare_build_workspace.sh" "$SCRIPT_DIR" "ipcheck"

############# 准备构建环境 #############

# 安装构建工具和应用所需的依赖包。
"$SCRIPT_DIR/../Common/apt/install_packages.sh" python3 python3-minimal python3-pip librsvg2-bin

############# 下载打包工具 #############

# 下载并校验打包工具及所需插件，随后加载构建环境配置。
source "$SCRIPT_DIR/../Common/linuxdeploy/prepare_linuxdeploy_tools.sh" "$TOOLS_DIR" "" "$INTERMEDIATE_APPIMAGE" "$RUNTIME_FILE"

############ 初始化 AppDir #############

# 首次运行 linuxdeploy，创建 AppDir 的基础目录。
"$SCRIPT_DIR/../Common/linuxdeploy/initialize_appdir.sh" "$APPDIR" "$TOOLS_DIR/linuxdeploy"

############ 下载并准备应用 #############

# 本程序专属处理：统一使用 /usr/bin/python3 识别版本并提取对应 APT 运行时包，避免与 PATH 中的解释器版本不一致。
PY_SERIES="$(/usr/bin/python3 -c 'import sys; print("{}.{}".format(sys.version_info[0], sys.version_info[1]))')"
PY_BIN="$(readlink -f /usr/bin/python3)"
LIBPYTHON_FILE="$(ldd "$PY_BIN" 2>/dev/null | sed -n 's/.* => \(.*libpython[^ ]*\) .*/\1/p' | awk 'NR==1 { print; exit }')" || true
LIBPYTHON_PKG=""
if [[ -n "$LIBPYTHON_FILE" && -e "$LIBPYTHON_FILE" ]]; then
  LIBPYTHON_PKG="$(dpkg -S "$LIBPYTHON_FILE" | awk -F: 'NR==1 { split($1, names, ","); gsub(/ /, "", names[1]); print names[1]; exit }')"
fi
mapfile -t RUNTIME_PACKAGES < <(
  {
    printf '%s\n' \
      python3-minimal \
      "python${PY_SERIES}-minimal" \
      "python${PY_SERIES}" \
      "libpython${PY_SERIES}-minimal" \
      "libpython${PY_SERIES}-stdlib"
    if [[ -n "$LIBPYTHON_PKG" ]]; then
      printf '%s\n' "$LIBPYTHON_PKG"
    fi
  } | awk 'NF && !seen[$0]++'
)

# 本程序专属处理：将动态识别的 Python 运行包同步到当前 APT 索引版本，确保精确下载一致。
"$SCRIPT_DIR/../Common/apt/install_packages.sh" --no-update "${RUNTIME_PACKAGES[@]}"

for package in "${RUNTIME_PACKAGES[@]}"; do
  status="$(dpkg-query -W -f='${Status}' "$package" 2>/dev/null || true)"
  [[ "$status" == "install ok installed" ]] || {
    echo "错误：构建环境缺少 $package。" >&2
    exit 1
  }
done

# 本程序专属处理：只提取当前构建环境的 Python 运行时到 AppDir，不把解释器版本当作应用版本。
"$SCRIPT_DIR/../Common/apt/extract_installed_package.sh" "python3" "$APPDIR" "${RUNTIME_PACKAGES[@]}" >/dev/null

# 本程序专属处理：显式指定 /usr/bin/python3 调用公共 PyPI 入口，完整安装 ai-ipcheck 及其全部依赖到包内独立目录并返回版本号。
VERSION="$("$SCRIPT_DIR/../Common/build/install_pypi_package.sh" "ai-ipcheck" "$APPDIR/usr/lib/ipcheck" "/usr/bin/python3")"

# 本程序专属处理：确认主包已完整写入包内独立目录。
[[ -d "$APPDIR/usr/lib/ipcheck/ipcheck" ]] || {
  echo "错误：未找到包内 ipcheck 模块目录。" >&2
  exit 1
}

########## 准备桌面资源和运行库 #########

# 本程序专属处理：上游 CLI 无图标和桌面入口，写入仓库自备 SVG 图标与终端桌面入口。
mkdir -p "$APPDIR/usr/share/applications" "$APPDIR/usr/share/icons/hicolor/scalable/apps"
install -Dm644 "$SCRIPT_DIR/resources/ipcheck.svg" "$APPDIR/usr/share/icons/hicolor/scalable/apps/ipcheck.svg"

cat > "$APPDIR/usr/share/applications/ipcheck.desktop" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=ipcheck
Exec=ipcheck --help
Icon=ipcheck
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

# 本程序专属处理：隔离包内 Python 运行环境，保留宿主时区、HOME 与代理环境变量供 ipcheck 诊断。
export PYTHONHOME="$HERE/usr"
export PYTHONPATH="$HERE/usr/lib/ipcheck"
export PYTHONNOUSERSITE=1
export PYTHONDONTWRITEBYTECODE=1

# 设置程序、运行库和共享数据的搜索路径。
export PATH="$HERE/usr/bin${PATH:+:$PATH}"
export LD_LIBRARY_PATH="$HERE/usr/lib:$HERE/usr/lib/x86_64-linux-gnu${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export XDG_DATA_DIRS="$HERE/usr/share${XDG_DATA_DIRS:+:$XDG_DATA_DIRS}"

# 启动包内程序，并保留传入的命令行参数。
exec "$HERE/usr/bin/python3" -m ipcheck "$@"
APPRUN

# 为启动脚本添加执行权限。
chmod +x "$APPDIR/AppRun"

############### 核心打包 ###############

# 本程序专属处理：入口为 Python 脚本，对包内解释器及标准库扩展模块目录收集共享库依赖。
PY_APP="$(readlink -f "$APPDIR/usr/bin/python3")"
PY_DYNLOAD="$APPDIR/usr/lib/python${PY_SERIES}/lib-dynload"
[[ -x "$PY_APP" && -d "$PY_DYNLOAD" ]] || {
  echo "错误：未找到包内 Python 解释器或 lib-dynload 目录。" >&2
  exit 1
}

# 再次运行 linuxdeploy，部署运行资源并生成中间 AppImage。
export ARCH=x86_64; linuxdeploy --appdir AppDir --deploy-deps-only "$PY_APP" --deploy-deps-only "$PY_DYNLOAD" --desktop-file "$APPDIR/usr/share/applications/ipcheck.desktop" --output appimage

############### 整理产物 ###############

# 封装最终 AppImage，成功后输出 SHA-256 校验值并保存版本号。
"$SCRIPT_DIR/../Common/linuxdeploy/package_appimage.sh" "$APPIMAGETOOL" "$APPDIR" "$OUTFILE" "$RUNTIME_FILE" "$VERSION"
