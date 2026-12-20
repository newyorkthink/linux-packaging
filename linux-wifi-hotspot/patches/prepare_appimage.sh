#!/usr/bin/env bash
set -Eeuo pipefail

# 取得模板传入的工作目录和本应用的专属文件目录。
phase="$1"
source_dir="$2"
appdir="$3"
patches="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
runtime="$appdir/usr/lib/wihotspot"
multiarch="$(dpkg-architecture -qDEB_HOST_MULTIARCH)"
system_lib="/usr/lib/$multiarch"
gtk_modules="gtk-3.0/3.0.0/immodules"

case "$phase" in
  prepare)
    # 本程序专属处理：保留上游图标和桌面文件，改用包内同名入口。
    sed -i 's|^Exec=.*|Exec=wihotspot|' "$appdir/usr/share/applications/wihotspot.desktop"
    install -m 0755 "$patches/wihotspot.sh" "$appdir/usr/bin/wihotspot"

    # 本程序专属处理：在依赖扫描前放入发行版提供的热点工具和许可证。
    for package in hostapd dnsmasq-base iw; do
      tool="${package%-base}"
      executable="$(dpkg-query -L "$package" | awk -F / -v name="$tool" 'NF > 1 && $(NF-1) ~ /^s?bin$/ && $NF == name && !path {path=$0} END {print path}')"
      install -m 0755 "$executable" "$appdir/usr/bin/$tool"
      install -Dm644 "/usr/share/doc/$package/copyright" "$appdir/usr/share/doc/$package/copyright"
    done

    # 本程序专属处理：为 GTK 插件提供发行版实际安装的模块索引工具。
    query="$(find "$system_lib" -name gtk-query-immodules-3.0 -type f -print -quit)"
    ln -s "$query" "$source_dir/tools/gtk-query-immodules-3.0"

    # 本程序专属处理：先部署输入模块，让 linuxdeploy 一并收集动态加载的依赖。
    for module in im-ibus.so im-fcitx5.so; do
      install -Dm644 "$system_lib/$gtk_modules/$module" "$appdir/usr/lib/$gtk_modules/$module"
    done

    # 从系统模块生成缓存，启动时再换成每次实际挂载的路径。
    "$query" "$system_lib/$gtk_modules/im-ibus.so" "$system_lib/$gtk_modules/im-fcitx5.so" |
      sed "s|$system_lib/$gtk_modules/|@IMMODULES@/|g" > "$source_dir/immodules.cache"

    # 从官方软件包补齐图标主题，保留 DEB 自带的应用图标。
    "$patches/../../Common/apt/extract_installed_package.sh" adwaita-icon-theme "$appdir" hicolor-icon-theme >&2

    # 只向模板返回本次正式发布包中的完整版本。
    dpkg-deb -f "$source_dir/linux-wifi-hotspot_amd64.deb" Version
    ;;
  finalize)
    # 本程序专属处理：GUI 的授权入口只在本应用内生效；后端使用单独的执行环境。
    install -Dm755 "$patches/authorize.sh" "$runtime/gui/pkexec"
    install -m 0755 "$patches/backend.sh" "$runtime/backend"
    install -m 0644 "$source_dir/immodules.cache" "$runtime/immodules.cache"

    # 本程序专属处理：只构建普通用户窗口的路径适配库，保留官方 DEB 的 GUI。
    gcc -shared -fPIC -O2 -Wall -Wextra -Werror "$patches/gui-paths.c" -o "$runtime/gui-paths.so" -ldl
    # 本程序专属处理：声明包内相对依赖，加载失败时阻止界面退回上游绝对路径。
    patchelf --add-needed "\$ORIGIN/../lib/wihotspot/gui-paths.so" "$appdir/usr/bin/wihotspot-gui"
    install -m 0755 "$patches/networkmanager.sh" "$runtime/networkmanager.sh"

    # 本程序专属处理：替换上游直接编辑 NetworkManager 主配置的函数。
    # 在退出清理中统一回收临时规则，避免依赖虚拟接口创建成功后才有的接口名。
    backend="$appdir/usr/bin/create_ap"
    awk '
      /^NETWORKMANAGER_CONF=/ { next }
      /^ADDED_UNMANAGED=$/ {
        replacing = 1
        print "source \"${BASH_SOURCE[0]%/*}/../lib/wihotspot/networkmanager.sh\" || exit 1"
        next
      }
      replacing {
        if (/^networkmanager_wait_until_unmanaged\(\) \{/) replacing = 2
        if (replacing == 2 && /^}$/) {
          replacing = 0
          replaced++
        }
        next
      }
      /^[[:space:]]+networkmanager_rm_unmanaged_if_needed / { next }
      /^[[:space:]]+networkmanager_fix_unmanaged$/ {
        print "    die \"System configuration changes are disabled in this AppImage.\""
        next
      }
      /^trap "cleanup" EXIT$/ {
        print "trap \"cleanup; wihotspot_nm_cleanup\" EXIT"
        print "trap \"clean_exit\" SIGTERM SIGHUP"
        cleanup++
        next
      }
      /^MAC_FILTER_ACCEPT=\/etc\/hostapd\/hostapd.accept$/ {
        print "MAC_FILTER_ACCEPT="
        next
      }
      /^write_config\(\) \{$/ || /^read_config\(\) \{$/ {
        print
        print "    die \"Use the AppImage window to load or save hotspot settings.\""
        next
      }
      { print }
      END {
        if (replacing || replaced != 1 || cleanup != 1) {
          print "无法定位上游 NetworkManager 函数或清理入口。" > "/dev/stderr"
          exit 1
        }
      }
    ' "$backend" > "$source_dir/create_ap"
    install -m 0755 "$source_dir/create_ap" "$backend"

    # 本程序专属处理：不允许热点脚本将宿主 dnsmasq 的 AppArmor 策略切换为投诉模式。
    sed -i '/^[[:space:]]*if COMPLAIN_CMD=$(command -v complain || command -v aa-complain); then$/,/^[[:space:]]*fi$/d' "$appdir/usr/bin/create_ap"
    ;;
  *)
    echo "未知的打包阶段：$phase" >&2
    exit 1
    ;;
esac
