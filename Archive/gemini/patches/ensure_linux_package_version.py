#!/usr/bin/env python3
"""Linux 补丁：当 package.json 缺少 version 字段时补齐来源版本号。

Windows 原版由 Gemini.exe 的 PE 版本资源提供 app.getVersion()；Linux 移植版使用通用
Electron 运行时，若 app.asar 内的 package.json 未声明 version，关于页面会退化为 0.0。
这里仅在 version 缺失或为空时写入本次 Omaha 来源版本号，不覆盖上游已有非空版本号。
"""

import json
import sys
from pathlib import Path

if len(sys.argv) != 3:
    raise SystemExit(
        f"用法：{sys.argv[0]} <已提取的 app.asar 目录> <source-version.txt>"
    )

asar_dir = Path(sys.argv[1])
version_file = Path(sys.argv[2])
pkg_path = asar_dir / "package.json"

if not pkg_path.is_file():
    raise SystemExit(f"错误：未找到 {pkg_path}")

source_version = version_file.read_text(encoding="utf-8").strip()
if not source_version:
    raise SystemExit(f"错误：来源版本文件为空：{version_file}")

data = json.loads(pkg_path.read_text(encoding="utf-8"))
if not isinstance(data, dict):
    raise SystemExit(f"错误：package.json 顶层不是对象：{pkg_path}")

current = data.get("version")
if isinstance(current, str) and current.strip():
    print(f"Gemini package.json already has version: {current.strip()}")
    raise SystemExit(0)

data["version"] = source_version
pkg_path.write_text(
    json.dumps(data, ensure_ascii=False, indent=2) + "\n",
    encoding="utf-8",
)
print(f"Patched Gemini package.json version: {source_version}")
