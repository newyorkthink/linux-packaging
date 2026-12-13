#!/usr/bin/env python3
"""根据 .github/appimage-apps.json 决定本次要构建的 AppImage Job。"""

from __future__ import annotations

import json
import os
import re
import subprocess
import sys
import time
from pathlib import Path


TRANSIENT_API_ERROR = re.compile(r"HTTP (?:408|429|5\d\d)|unexpected end of JSON input")


def normalize_search(value: str) -> str:
    return re.sub(r"[^a-z0-9]", "", value.lower())


def git_ok(args: list[str]) -> bool:
    return subprocess.call(args, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL) == 0


def git_out(args: list[str]) -> str:
    return subprocess.check_output(args, text=True)


def find_active_full_build() -> dict | None:
    repo = (os.environ.get("GITHUB_REPOSITORY") or "").strip()
    if not repo:
        raise SystemExit("缺少 GITHUB_REPOSITORY，无法检查进行中的全量 AppImage 构建。")

    current_run_id_raw = (os.environ.get("GITHUB_RUN_ID") or "").strip()
    current_run_id = int(current_run_id_raw) if current_run_id_raw.isdigit() else None
    endpoint = f"repos/{repo}/actions/workflows/build.yml/runs?branch=main&per_page=30"

    raw = ""
    for attempt in range(1, 4):
        result = subprocess.run(
            ["gh", "api", "-H", "Cache-Control: no-cache", endpoint],
            text=True,
            capture_output=True,
        )
        if result.returncode == 0:
            raw = result.stdout
            break
        detail = (result.stderr or result.stdout).strip()
        print(
            f"查询进行中的全量 AppImage 构建失败（第 {attempt}/3 次，退出码 {result.returncode}）：{detail}",
            file=sys.stderr,
        )
        if attempt == 3 or not TRANSIENT_API_ERROR.search(detail):
            reason = detail or f"退出码 {result.returncode}"
            raise SystemExit(f"查询进行中的全量 AppImage 构建失败：{reason}")
        time.sleep(attempt * 2)

    try:
        data = json.loads(raw)
    except json.JSONDecodeError as exc:
        raise SystemExit(f"查询进行中的全量 AppImage 构建响应不是有效 JSON：{exc}") from exc

    runs = data.get("workflow_runs") if isinstance(data, dict) else None
    if not isinstance(runs, list):
        raise SystemExit("查询进行中的全量 AppImage 构建返回格式无效。")

    self_started = ""
    if current_run_id is not None:
        for run in runs:
            if isinstance(run, dict) and run.get("id") == current_run_id:
                self_started = str(run.get("run_started_at") or run.get("created_at") or "")
                break

    for run in runs:
        if not isinstance(run, dict):
            continue
        run_id = run.get("id")
        if type(run_id) is not int:
            continue
        if current_run_id is not None and run_id == current_run_id:
            continue
        if run.get("status") == "completed":
            continue
        event = run.get("event")
        display_title = run.get("display_title")
        is_full = event == "schedule" or (
            event == "workflow_dispatch"
            and isinstance(display_title, str)
            and (display_title == "Build all AppImages" or display_title.casefold() == "build all")
        )
        if not is_full:
            continue
        other_started = str(run.get("run_started_at") or run.get("created_at") or "")
        if current_run_id is not None:
            if self_started and other_started:
                if (other_started, run_id) >= (self_started, current_run_id):
                    continue
            elif run_id >= current_run_id:
                continue
        return run

    return None


def report_skipped_full_build(active_run: dict) -> None:
    run_number = active_run.get("run_number", "?")
    event = active_run.get("event", "unknown")
    status = active_run.get("status", "unknown")
    html_url = active_run.get("html_url")
    link_suffix = f"：{html_url}" if isinstance(html_url, str) and html_url.startswith("https://") else ""
    print(
        f"已有全量 AppImage 构建 #{run_number}（{event}，{status}）正在进行，跳过本次重复全量构建{link_suffix}",
        flush=True,
    )
    summary_path = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary_path:
        run_ref = (
            f"[#{run_number}]({html_url})"
            if isinstance(html_url, str) and html_url.startswith("https://")
            else f"#{run_number}"
        )
        with Path(summary_path).open("a", encoding="utf-8") as fh:
            fh.write(
                f"已有全量 AppImage 构建 {run_ref}（`{event}`，`{status}`）正在进行，本次重复全量构建已跳过。\n"
            )


def resolve_search(catalog: list[dict], query_raw: str) -> str:
    query = normalize_search(query_raw)
    if not query:
        raise SystemExit(f"模糊输入没有有效字符：{query_raw}")
    if query == "all":
        return "all"
    exact: list[dict] = []
    fuzzy: list[dict] = []
    for app in catalog:
        key_n = normalize_search(app["key"])
        script_n = normalize_search(app["script"])
        dir_n = normalize_search(app["dir"])
        name_n = normalize_search(app["name"])
        if query in (key_n, script_n, dir_n, name_n):
            exact.append(app)
        elif query in key_n or query in script_n or query in dir_n or query in name_n:
            fuzzy.append(app)
    matches = exact or fuzzy
    if len(matches) == 1:
        print(f"模糊输入已匹配：{query_raw} -> {matches[0]['script']}", flush=True)
        return matches[0]["script"]
    if not matches:
        raise SystemExit(f"未找到匹配脚本：{query_raw}")
    print(f"模糊输入匹配到多个脚本：{query_raw}", file=sys.stderr)
    for app in matches:
        print(f"  - {app['script']}", file=sys.stderr)
    raise SystemExit(1)


def main() -> None:
    catalog = json.loads(Path(".github/appimage-apps.json").read_text(encoding="utf-8"))["apps"]
    keys = [app["key"] for app in catalog]
    script_key = {app["script"]: app["key"] for app in catalog}
    dir_key = {app["dir"]: app["key"] for app in catalog}

    event_name = os.environ["EVENT_NAME"]
    selected_script = os.environ.get("SELECTED_SCRIPT") or "all"
    script_search = os.environ.get("SCRIPT_SEARCH") or ""
    release_integrity_repair = (os.environ.get("RELEASE_INTEGRITY_REPAIR") or "").lower() == "true"
    release_integrity_keys = os.environ.get("RELEASE_INTEGRITY_KEYS") or ""
    before_sha = os.environ.get("BEFORE_SHA") or ""
    after_sha = os.environ["AFTER_SHA"]
    build = {key: False for key in keys}

    def select_all() -> None:
        for key in keys:
            build[key] = True

    if release_integrity_repair:
        if event_name != "workflow_dispatch":
            raise SystemExit("Release 完整性自愈只能通过 workflow_dispatch 运行。")
        try:
            repair_keys = json.loads(release_integrity_keys)
        except json.JSONDecodeError as exc:
            raise SystemExit(f"Release 完整性自愈 key 不是有效 JSON：{exc}") from exc
        if not isinstance(repair_keys, list) or not repair_keys:
            raise SystemExit("Release 完整性自愈 key 必须是非空 JSON 数组。")
        if any(not isinstance(key, str) or not key for key in repair_keys):
            raise SystemExit("Release 完整性自愈 key 必须全部是非空字符串。")
        unknown_keys = sorted(set(repair_keys) - set(keys))
        if unknown_keys:
            raise SystemExit("Release 完整性自愈包含未知构建 key：" + ", ".join(unknown_keys))
        for key in dict.fromkeys(repair_keys):
            build[key] = True
    elif event_name == "workflow_dispatch" and script_search.strip():
        selected_script = resolve_search(catalog, script_search)

    requested_full_build = False
    if release_integrity_repair:
        pass
    elif event_name == "workflow_dispatch":
        if selected_script == "all":
            requested_full_build = True
        elif selected_script in script_key:
            build[script_key[selected_script]] = True
        else:
            selected_script = resolve_search(catalog, selected_script)
            if selected_script == "all":
                requested_full_build = True
            else:
                build[script_key[selected_script]] = True
    elif event_name == "push":
        missing_before = (not before_sha or re.fullmatch(r"0+", before_sha)
                          or not git_ok(["git", "cat-file", "-e", f"{before_sha}^{{commit}}"]))
        if missing_before:
            changed = git_out(["git", "show", "--pretty=", "--name-only", after_sha])
        else:
            changed = git_out(["git", "diff", "--name-only", before_sha, after_sha])
        # 应用根目录内未登记的构建脚本不触发正式构建，不依赖备份后缀。
        files = [
            line for line in changed.splitlines()
            if line and not (
                Path(line).parent.as_posix() in dir_key
                and Path(line).match("build_*.sh")
                and line not in script_key
            )
        ]
        if any(path.startswith(".github/actions/build-anylinux/") for path in files):
            select_all()
        else:
            markers = [path for path in files if path.startswith("Common/")]
            if "Common/download/download_file.sh" in markers:
                markers.append("Common/linuxdeploy/prepare_linuxdeploy_tools.sh")
            # 图标准备脚本由 linuxdeploy 中间封装和最终封装入口共同调用。
            if "Common/appimage/prepare_appdir_for_appimagetool.sh" in markers:
                markers.extend((
                    "Common/linuxdeploy/prepare_linuxdeploy_tools.sh",
                    "Common/linuxdeploy/package_appimage.sh",
                ))
            if markers:
                for app in catalog:
                    script_path = Path(app["script"])
                    if not script_path.is_file():
                        continue
                    script_text = script_path.read_text(encoding="utf-8")
                    if any(marker in script_text for marker in markers):
                        build[app["key"]] = True

            # 公共发布脚本由共享 Arch 构建步骤和所有独立任务共同调用。
            if "Common/github/publish_release_asset.sh" in files:
                select_all()

            for path in files:
                if path == ".github/scripts/ci_build_dingtalk.sh":
                    build["dingtalk"] = True
                else:
                    top = path.split("/", 1)[0]
                    if top in dir_key:
                        build[dir_key[top]] = True
    elif event_name == "schedule":
        if os.environ.get("DAILY_BUILD_PAUSED") != "true":
            requested_full_build = True
    else:
        raise SystemExit(1)

    if requested_full_build:
        active_run = find_active_full_build()
        if active_run is not None:
            report_skipped_full_build(active_run)
        else:
            select_all()

    selected_standard = [app for app in catalog if app.get("kind") == "standard" and build[app["key"]]]
    selected_standard.sort(key=lambda app: app["name"].casefold())
    builds_json = {key: ("true" if build[key] else "false") for key in keys}
    should_build = any(build.values())
    matrix = {
        "include": [
            {
                "name": app["name"],
                "script": app["script"],
                "artifact_dir": app["artifact_dir"],
                "release_name": app["release_name"],
                "software_key": app.get("software_key", ""),
                "run_from_root": app.get("run_from_root", "false"),
            }
            for app in selected_standard
        ]
    }

    out = Path(os.environ["GITHUB_OUTPUT"])
    with out.open("a", encoding="utf-8") as fh:
        fh.write(f"builds={json.dumps(builds_json, separators=(',', ':'))}\n")
        fh.write(f"should_build={'true' if should_build else 'false'}\n")
        fh.write(f"standard_count={len(matrix['include'])}\n")
        if matrix["include"]:
            fh.write("matrix<<MATRIX_EOF\n")
            fh.write(json.dumps(matrix, separators=(",", ":")) + "\n")
            fh.write("MATRIX_EOF\n")
        else:
            fh.write("matrix=\n")


if __name__ == "__main__":
    main()
