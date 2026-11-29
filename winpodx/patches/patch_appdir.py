#!/usr/bin/env python3
"""对解包后的官方 WinPodX AppDir 应用音频回退与 AppRun 路径补丁。"""

from pathlib import Path
import sys


def patch_rdp_audio(appdir: Path) -> None:
    rdp_files = list((appdir / "opt/python/lib").glob("*/site-packages/winpodx/core/rdp.py"))
    if len(rdp_files) != 1:
        raise SystemExit(f"错误：无法唯一定位 winpodx/core/rdp.py（找到 {len(rdp_files)} 处）。")

    rdp_path = rdp_files[0]
    text = rdp_path.read_text(encoding="utf-8")
    old = '        "/sound:sys:alsa",\n'
    new = '''        "/sound:sys:"
        + (
            "pulse"
            if (
                os.environ.get("PULSE_SERVER")
                or (
                    Path(
                        os.environ.get(
                            "XDG_RUNTIME_DIR",
                            f"/run/user/{os.getuid()}",
                        )
                    )
                    / "pulse/native"
                ).exists()
            )
            else "alsa"
        ),
'''
    if text.count(old) != 1:
        raise SystemExit("错误：上游音频参数已变化，替换目标不是唯一的一处。")
    rdp_path.write_text(text.replace(old, new, 1), encoding="utf-8")


def patch_apprun(appdir: Path) -> None:
    apprun_path = appdir / "AppRun"
    text = apprun_path.read_text(encoding="utf-8")

    qt_roots = list((appdir / "opt/python/lib").glob("*/site-packages/PySide6/Qt"))
    if len(qt_roots) != 1:
        raise SystemExit(f"错误：无法唯一定位 PySide6 Qt 目录（找到 {len(qt_roots)} 处）。")
    qt_rel = qt_roots[0].relative_to(appdir).as_posix()

    appdir_line = 'APPDIR="$(dirname "$(readlink -f "$0")")"\n'
    ld_line = 'export LD_LIBRARY_PATH="$APPDIR/usr/lib:$APPDIR/opt/python/lib:$LD_LIBRARY_PATH"\n'

    if text.count(appdir_line) != 1:
        raise SystemExit("错误：AppRun 的 APPDIR 定义不是唯一的一处。")
    if text.count(ld_line) != 1:
        raise SystemExit("错误：AppRun 的 LD_LIBRARY_PATH 定义已变化。")

    appdir_patch = appdir_line + (
        "export APPDIR\n"
        'export WINPODX_BUNDLE_DIR="$APPDIR/opt/python/share/winpodx"\n'
        f'QT_ROOT="$APPDIR/{qt_rel}"\n'
        'export QT_PLUGIN_PATH="$QT_ROOT/plugins"\n'
        'export QT_QPA_PLATFORM_PLUGIN_PATH="$QT_ROOT/plugins/platforms"\n'
    )
    ld_patch = (
        'export LD_LIBRARY_PATH="$QT_ROOT/lib:$APPDIR/usr/lib:'
        '$APPDIR/opt/python/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"\n'
    )
    patched = text.replace(appdir_line, appdir_patch, 1).replace(ld_line, ld_patch, 1)
    apprun_path.write_text(patched, encoding="utf-8")


def main() -> None:
    if len(sys.argv) != 2:
        raise SystemExit(f"用法：{sys.argv[0]} <AppDir>")
    appdir = Path(sys.argv[1])
    if not appdir.is_dir():
        raise SystemExit(f"错误：找不到 AppDir：{appdir}")
    patch_rdp_audio(appdir)
    patch_apprun(appdir)


if __name__ == "__main__":
    main()
