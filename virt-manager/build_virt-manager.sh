#!/usr/bin/env bash

# 命令失败、用了没定义的变量，或管道里任一命令失败，就退出。
set -Eeuo pipefail

# 切到脚本所在目录，后面的 AppDir 和 dist 都写在这里。
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# 打包工具。GTK、输入法不要塞进这一行。
"$SCRIPT_DIR/../Common/arch/install_packages.sh" --base
# 安装官方软件包及运行依赖。
"$SCRIPT_DIR/../Common/arch/install_packages.sh" "virt-manager" virt-install libvirt libvirt-python qemu-desktop qemu-tools qemu-ui-gtk virt-viewer edk2-ovmf spice-gtk swtpm virtiofsd dnsmasq osinfo-db gtk3 ibus fcitx5-gtk adwaita-icon-theme wqy-microhei bubblewrap pacman-contrib

# 清掉上次的打包目录。
"$SCRIPT_DIR/../Common/build/prepare_x86_64_workspace.sh" "$SCRIPT_DIR" --skip-create AppDir dist


# 把当前机器架构传给 quick-sharun。
export ARCH="$(uname -m)"
# 使用系统里装好的图标。
export ICON="/usr/share/icons/hicolor/256x256/apps/virt-manager.png"
# 使用系统里装好的桌面入口文件。
export DESKTOP="/usr/share/applications/virt-manager.desktop"
# 把 AppImage 写到脚本目录下的 dist。
export OUTPATH="$SCRIPT_DIR/dist"
# 固定最终 AppImage 的文件名。
export OUTNAME="virt-manager.AppImage"
# 本程序专属处理：收集阶段跳过启动跟踪。
export STRACE_MODE=0

# 读取本次打包使用的版本。
VERSION="$("$SCRIPT_DIR/../Common/build/read_app_version.sh" pacman "virt-manager")"

# 收集程序及其运行依赖。
quick-sharun /usr/bin/virt-manager /usr/bin/bwrap /usr/lib/gtk-3.0/3.0.0/immodules/im-ibus.so /usr/lib/gtk-3.0/3.0.0/immodules/im-fcitx5.so /usr/bin/qemu-* /usr/lib/qemu/*.so /usr/bin/remote-viewer /usr/share/qemu

# 本程序专属处理：remote-viewer 读取 virt-viewer 的消息目录，收集后补回简体中文翻译。
install -Dm644 /usr/share/locale/zh_CN/LC_MESSAGES/virt-viewer.mo AppDir/share/locale/zh_CN/LC_MESSAGES/virt-viewer.mo
# 本程序专属处理：独立启动 QEMU 时，GTK 菜单从外层翻译目录读取简体中文消息。
install -Dm644 /usr/share/locale/zh_CN/LC_MESSAGES/qemu.mo AppDir/share/locale/zh_CN/LC_MESSAGES/qemu.mo

# 本程序专属处理：按已安装包的依赖关系收集服务、驱动、Python 模块、固件和桌面资源。
for package in virt-manager virt-install virt-viewer libvirt qemu-desktop qemu-tools edk2-ovmf swtpm virtiofsd dnsmasq osinfo-db ibus fcitx5-gtk adwaita-icon-theme wqy-microhei bubblewrap bash coreutils shared-mime-info; do
  # 本程序专属处理：只解析本次安装的运行依赖。
  pactree -u "$package"
done > dist/runtime-packages.txt
# 本程序专属处理：合并多个入口共用的依赖，保留实际安装的包名。
mapfile -t packages < <(awk '{print $1}' dist/runtime-packages.txt | sort -u)
# 本程序专属处理：按包清单保留原安装路径，仅复制运行所需的程序、库、资源和默认配置。
pacman -Qql "${packages[@]}" | awk '
  /\/$/ || /\/__pycache__\// || /\.(a|pyc)$/ { next }
  /^\/usr\/bin\/virt-manager$/ || /\/LC_MESSAGES\/virt-manager\.mo$/ { next }
  /^\/usr\/bin\/(bash|sh|env|coreutils|mkdir|sleep|stat|python[0-9.]*|virsh|virt[^/]*|qemu[^/]*|swtpm[^/]*|certtool|dnsmasq|ibus|bwrap)$/ { print; next }
  /^\/usr\/lib\/(debug|modules|pkgconfig)\// { next }
  /^\/usr\/lib\// || /^\/etc\/(libvirt|fonts)\// || /^\/etc\/swtpm[^/]*\.conf$/ { print; next }
  /^\/usr\/share\/(doc|man|info|gtk-doc|i18n|bash-completion|zsh|fish)\// { next }
  /^\/usr\/share\/locale\// && !/^\/usr\/share\/locale\/zh_CN\// { next }
  /^\/usr\/share\// { print }
' | rsync -a --no-recursive --ignore-missing-args --chmod=ug-s --files-from=- / AppDir/runtime/
# 本程序专属处理：将 quick-sharun 收集的图形入口放到包内 Python 使用的安装路径。
install -Dm755 AppDir/bin/virt-manager AppDir/runtime/usr/bin/virt-manager
# 本程序专属处理：从 virt-install 安装的翻译文件中取出 Virt Manager 的简体中文消息。
install -Dm644 /usr/share/locale/zh_CN/LC_MESSAGES/virt-manager.mo AppDir/runtime/usr/share/locale/zh_CN/LC_MESSAGES/virt-manager.mo
# 本程序专属处理：让包内服务与图形界面共用同一套 Python、GTK 和 libvirt 路径。
install -Dm755 "$SCRIPT_DIR/virt-manager-session.sh" AppDir/runtime/usr/bin/virt-manager-session
# 本程序专属处理：生成包内 GTK 和 Virt Manager 使用的设置索引。
glib-compile-schemas AppDir/runtime/usr/share/glib-2.0/schemas
# 本程序专属处理：按包内可见的绝对路径登记 GTK 3 输入模块。
gtk-query-immodules-3.0 /usr/lib/gtk-3.0/3.0.0/immodules/im-ibus.so /usr/lib/gtk-3.0/3.0.0/immodules/im-fcitx5.so > AppDir/runtime/usr/lib/gtk-3.0/3.0.0/immodules.cache
# 本程序专属处理：为包内文件选择器生成文件类型索引。
update-mime-database AppDir/runtime/usr/share/mime

# 本程序专属处理：缺少图形界面、会话服务或虚拟化后端时，不能发布残缺的包。
for program in virt-manager virtqemud virtlogd virtstoraged virsh qemu-system-x86_64 qemu-img swtpm swtpm_setup swtpm_localca swtpm_cert certtool; do
  [[ -x "AppDir/runtime/usr/bin/$program" ]] || {
    printf '错误：包内缺少 %s。\n' "$program" >&2
    exit 1
  }
done
# 本程序专属处理：确认包内同时提供 SPICE 客户端库和 QEMU 显示模块。
if ! compgen -G 'AppDir/runtime/usr/lib/libspice-client-gtk-3.0.so.*' >/dev/null || [[ ! -f AppDir/runtime/usr/lib/qemu/ui-spice-core.so ]]; then
  echo "错误：包内缺少 SPICE 图形组件。" >&2
  exit 1
fi

# 在包里生成中文 locale，运行时不依赖用户机器是否生成过。
mkdir -p AppDir/lib/locale
localedef --no-archive -i zh_CN -f UTF-8 AppDir/lib/locale/zh_CN.utf8
cat >> AppDir/.env <<'EOF'
LANG=zh_CN.UTF-8
LANGUAGE=zh_CN:zh
LC_MESSAGES=zh_CN.UTF-8
LOCPATH=${SHARUN_DIR}/lib/locale
EOF

# 本程序专属处理：留空附属 UID 列表，让 libvirt 只映射当前用户。
install -Dm644 /dev/null AppDir/runtime/etc/subuid
# 本程序专属处理：留空附属 GID 列表，让 libvirt 只映射当前用户的主组。
install -Dm644 /dev/null AppDir/runtime/etc/subgid

# 本程序专属处理：通过标准入口的 hook 启动包内用户会话，保留图形、音频和输入法连接。
cat > AppDir/bin/90-virt-manager-runtime.hook <<'HOOK'
# 本程序专属处理：优先按软链接名分派，直接运行 AppImage 时从首个参数识别工具。
case "${ARG0##*/}" in
  virsh|virt-install|virt-clone|virt-xml|qemu|qemu-*|remote-viewer)
    set -- "${ARG0##*/}" "$@"
    ;;
esac
# 本程序专属处理：保留 qemu 的默认模拟器和按首个参数选择 QEMU 工具的用法。
if [ "${1-}" = qemu ]; then
  shift
  case "${1-}" in
    qemu-*|remote-viewer) ;;
    *) set -- qemu-system-x86_64 "$@" ;;
  esac
fi
# 本程序专属处理：独立工具沿用调用者的工作目录，管理界面仍从主目录启动。
workdir=$HOME
case "${1-}" in
  qemu-system-x86_64|qemu-system-i386|qemu-img|qemu-io|qemu-nbd|qemu-edid|qemu-keymap|qemu-storage-daemon|remote-viewer)
    tool=$1
    shift
    exec "$APPDIR/bin/$tool" "$@"
    ;;
  qemu-*)
    printf '不支持的 QEMU 命令：%s。\n' "$1" >&2
    exit 127
    ;;
  virsh|virt-install|virt-clone|virt-xml)
    # 本程序专属处理：管理命令只在已映射的目录内沿用当前路径，不额外挂载宿主目录。
    case "$PWD" in
      "$HOME"|"$HOME"/*|"$XDG_RUNTIME_DIR"|"$XDG_RUNTIME_DIR"/*) workdir=$PWD ;;
      *) workdir=/ ;;
    esac
    ;;
  virt-manager) ;;
  *) set -- virt-manager "$@" ;;
esac
# 本程序专属处理：保留用户参数，避免宿主库路径、Python 路径和语言设置覆盖包内环境。
set -- -- /usr/bin/virt-manager-session "$@"
# 本程序专属处理：只向包内传递当前用户和桌面会话需要的环境变量。
for name in HOME USER LOGNAME XDG_RUNTIME_DIR XDG_CONFIG_HOME XDG_DATA_HOME XDG_CACHE_HOME XDG_SESSION_TYPE XDG_CURRENT_DESKTOP DISPLAY WAYLAND_DISPLAY XAUTHORITY DBUS_SESSION_BUS_ADDRESS PULSE_SERVER PIPEWIRE_RUNTIME_DIR GTK_IM_MODULE XMODIFIERS IBUS_ADDRESS; do
  if value=$(printenv "$name"); then
    set -- --setenv "$name" "$value" "$@"
  fi
done
# 本程序专属处理：进入独立的挂载命名空间前移除外部加载器设置。
unset LD_PRELOAD LD_LIBRARY_PATH LD_AUDIT
# 本程序专属处理：用包内加载器直接执行收集到的 Bubblewrap，避免包装入口重新挂载宿主临时目录或覆盖程序路径。
exec "$APPDIR/runtime/usr/lib/ld-linux-x86-64.so.2" --inhibit-cache --library-path "$APPDIR/runtime/usr/lib" "$APPDIR/shared/bin/bwrap" \
  --ro-bind "$APPDIR/runtime/usr" /usr \
  --symlink usr/bin /bin --symlink usr/bin /sbin \
  --symlink usr/lib /lib --symlink usr/lib /lib64 \
  --ro-bind "$APPDIR/runtime/etc/libvirt" /etc/libvirt \
  --ro-bind "$APPDIR/runtime/etc/fonts" /etc/fonts \
  --ro-bind-try "$APPDIR/runtime/etc/swtpm_setup.conf" /etc/swtpm_setup.conf \
  --ro-bind-try "$APPDIR/runtime/etc/swtpm-localca.conf" /etc/swtpm-localca.conf \
  --ro-bind-try /etc/passwd /etc/passwd --ro-bind-try /etc/group /etc/group \
  --ro-bind "$APPDIR/runtime/etc/subuid" /etc/subuid \
  --ro-bind "$APPDIR/runtime/etc/subgid" /etc/subgid \
  --ro-bind-try /etc/machine-id /etc/machine-id --ro-bind-try /etc/localtime /etc/localtime \
  --ro-bind-try /etc/hosts /etc/hosts --ro-bind-try /etc/resolv.conf /etc/resolv.conf \
  --proc /proc --ro-bind /sys /sys --dev /dev \
  --dev-bind-try /dev/kvm /dev/kvm --dev-bind-try /dev/dri /dev/dri \
  --ro-bind-try /run/udev /run/udev --symlink /run /var/run \
  --tmpfs /tmp --ro-bind-try /tmp/.X11-unix /tmp/.X11-unix --dir /var/tmp \
  --bind "${HOME:?缺少用户主目录}" "$HOME" --chdir "$workdir" \
  --bind "${XDG_RUNTIME_DIR:?缺少用户运行目录}" "$XDG_RUNTIME_DIR" \
  --ro-bind "$APPDIR/lib/locale" /app-locale \
  --clearenv --setenv PATH /usr/bin --setenv PYTHONNOUSERSITE 1 \
  --setenv XDG_DATA_DIRS /usr/share --setenv LOCPATH /app-locale \
  --setenv LANG zh_CN.UTF-8 --setenv LANGUAGE zh_CN:zh --setenv LC_MESSAGES zh_CN.UTF-8 \
  "$@"
HOOK

# 本程序专属处理：为 Linux 共享目录安装可选的普通用户映射入口，保留默认的 virtiofsd。
install -Dm755 "$SCRIPT_DIR/virtiofsd-user.sh" AppDir/runtime/usr/lib/virtiofsd-user

# 本程序专属处理：让添加硬件界面为本地 Linux 虚拟机新建的可写 VirtioFS 共享自动选择普通用户映射。
patch --batch --forward --fuzz=0 --no-backup-if-mismatch -p1 -d AppDir/runtime/usr/share/virt-manager < "$SCRIPT_DIR/patches/virtiofs-linux-user.patch"

# 本程序专属处理：预编译只读运行目录中的 Python 模块，按包内的 /usr 路径记录源码位置。
/usr/bin/python3 -I -m compileall -q --invalidation-mode unchecked-hash -s AppDir/runtime -p / AppDir/runtime/usr/lib/python3.*/ AppDir/runtime/usr/share/virt-manager

# 本程序专属处理：将已读取的软件版本传给封装工具，写入桌面入口。
export VERSION

# 把 AppDir 打成 AppImage。
quick-sharun --make-appimage

# 打包成功后用公共脚本记下版本。
"$SCRIPT_DIR/../Common/build/save_appimage_version.sh" "dist/virt-manager.AppImage" "$VERSION" dist/version.txt
