#!/usr/bin/env bash

# 命令失败、引用未定义变量或管道执行失败时退出。
set -Eeuo pipefail

# 由调用方提供仓库、软件包和输出路径，不在公共入口固定应用。
if [[ "${1:-}" == --batch ]]; then
  if (( $# < 8 )); then
    echo "用法：$0 --batch <HTTPS 仓库根地址> <suite> <component> <HTTPS 官方密钥地址> <新输出目录> <包名:架构[:索引架构]> <包名:架构[:索引架构]> [...]" >&2
    exit 2
  fi
elif (( $# != 8 && $# != 9 )); then
  echo "用法：$0 <HTTPS 仓库根地址> <suite> <component> <包名> <架构> <HTTPS 官方密钥地址> <输出 DEB> <来源版本文件> [索引架构]" >&2
  exit 2
fi
# 定位现有公共下载入口，不依赖调用者当前目录。
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

# 构建环境提前提供校验工具，公共下载入口不安装依赖。
for command_name in python3 gpg gpgv dpkg dpkg-deb; do
  command -v "$command_name" >/dev/null 2>&1 || {
    echo "错误：APT 仓库下载需要 $command_name。" >&2
    exit 1
  }
done

# 解析签名索引，校验并下载当前最高版本；不安装或执行应用。
python3 - "$SCRIPT_DIR" "$@" <<'PY'
from datetime import datetime, timezone
from email.utils import parsedate_to_datetime
import functools
import gzip
import lzma
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
from urllib.parse import urlsplit


def fail(message):
    raise SystemExit(f"错误：{message}")


def https_url(value):
    parsed = urlsplit(value)
    parsed.port
    if (
        parsed.scheme != "https" or not parsed.hostname
        or parsed.username is not None or parsed.password is not None
        or parsed.query or parsed.fragment
        or "\\" in value
        or re.search(r"[\x00-\x20\x7f]", value)
    ):
        fail("仓库和密钥必须使用不带凭据、查询参数或片段的 HTTPS 地址。")
    return value


# 读取 Debian 控制字段及续行，拒绝重复键，避免混用冲突的签名数据。
def fields(paragraph):
    result = {}
    key = None
    for line in paragraph.strip().splitlines():
        if line.startswith((" ", "\t")) and key is not None:
            result[key] += "\n" + line.strip()
        else:
            key, separator, value = line.partition(":")
            if not separator or not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9-]*", key) or key in result:
                fail("APT 元数据包含无效或重复字段。")
            result[key] = value.strip()
    return result


# 按 RFC 4880 第 7 节严格拆分单一明文签名块的 InRelease，拒绝多块拼接或尾随杂项。
def split_clearsigned_inrelease(raw_text):
    lines = [line[:-1] if line.endswith("\r") else line for line in raw_text.split("\n")]
    if not lines or lines[0].rstrip(" \t") != "-----BEGIN PGP SIGNED MESSAGE-----":
        fail("InRelease 缺少合法的 OpenPGP 明文签名头。")
    index = 1
    while index < len(lines) and lines[index].strip(" \t") != "":
        if lines[index].startswith("-----"):
            fail("InRelease 签名头格式无效。")
        index += 1
    if index >= len(lines):
        fail("InRelease 缺少签名头与正文的分隔空行。")
    index += 1
    body_lines = []
    while index < len(lines) and lines[index].rstrip(" \t") != "-----BEGIN PGP SIGNATURE-----":
        line = lines[index]
        marker = line.rstrip(" \t")
        if marker in ("-----BEGIN PGP SIGNED MESSAGE-----", "-----END PGP SIGNATURE-----"):
            fail("InRelease 正文包含非法 OpenPGP 边界。")
        # 按 RFC 4880 第 7.1 节还原 dash-escaping，并移除行尾空格和制表符以与独立文本签名哈希一致。
        if line.startswith("- "):
            line = line[2:]
        body_lines.append(line.rstrip(" \t"))
        index += 1
    if index >= len(lines) or not body_lines:
        fail("InRelease 缺少正文或签名块。")
    sig_lines = [lines[index]]
    index += 1
    found_end = False
    while index < len(lines):
        line = lines[index]
        marker = line.rstrip(" \t")
        if marker in ("-----BEGIN PGP SIGNED MESSAGE-----", "-----BEGIN PGP SIGNATURE-----"):
            fail("InRelease 不允许包含多个签名消息或签名块。")
        sig_lines.append(line)
        index += 1
        if marker == "-----END PGP SIGNATURE-----":
            found_end = True
            break
    if not found_end:
        fail("InRelease 缺少 OpenPGP 签名结束标记。")
    if any(extra.strip(" \t") != "" for extra in lines[index:]):
        fail("InRelease 签名块之后存在多余内容。")
    return "\n".join(body_lines), "\n".join(sig_lines) + "\n"


# 使用 Debian 自身的版本排序，保留 epoch、预发布标记和包修订号的语义。
def compare_versions(left, right):
    for relation, result in (("lt", -1), ("gt", 1)):
        status = subprocess.run(
            ["dpkg", "--compare-versions", left, relation, right], check=False,
        ).returncode
        if status == 0:
            return result
        if status != 1:
            fail("APT 索引包含无效的 Debian 版本。")
    return 0


def main():
    script_dir, *arguments = sys.argv[1:]
    batch = arguments[0] == "--batch"
    if batch:
        _, repository, suite, component, key_url, output, *requests = arguments
        specs = []
        for request in requests:
            parts = request.split(":")
            if len(parts) not in (2, 3):
                fail("批量包规格必须为包名:架构[:索引架构]。")
            package, architecture = parts[:2]
            specs.append((package, architecture, parts[2] if len(parts) == 3 else architecture))
        if len({(name, arch) for name, arch, _ in specs}) != len(specs):
            fail("批量下载的包名与架构不能重复。")
    else:
        repository, suite, component, package, architecture, key_url, output, version_file, *index = arguments
        # 显式索引架构可从架构索引精确选择 all 包。
        specs = [(package, architecture, index[0] if index else architecture)]
    repository = https_url(repository).rstrip("/")
    key_url = https_url(key_url)
    for token in (suite, component, *(part for spec in specs for part in spec)):
        if not re.fullmatch(r"[a-z0-9][a-z0-9+.-]*", token):
            fail("suite、component、包名、包架构或索引架构无效。")
    if not output or (not batch and not version_file):
        fail("下载和来源版本的输出路径不能为空。")
    output = Path(output).absolute()
    if batch:
        if os.path.lexists(output):
            fail("批量下载的输出目录必须尚不存在。")
    else:
        version_file = Path(version_file).absolute()
        if output.resolve() == version_file.resolve():
            fail("DEB 和来源版本文件必须使用不同路径。")
        if output.is_dir() or version_file.is_dir():
            fail("DEB 和来源版本文件的输出路径不能是目录。")
        version_file.parent.mkdir(parents=True, exist_ok=True)
    output.parent.mkdir(parents=True, exist_ok=True)
    downloader = Path(script_dir) / "download_file.sh"
    if not os.access(downloader, os.X_OK):
        fail("公共 download_file.sh 不存在或不可执行。")

    transient_curl_codes = {6, 7, 16, 18, 28, 35, 52, 55, 56, 92}

    def download(url, destination, digest=None):
        args = [str(downloader), url, str(destination)]
        if digest is not None:
            args.append(digest)
        result = subprocess.run(args, check=False, stdout=sys.stderr)
        if result.returncode in transient_curl_codes:
            # 首轮遇到 DNS、连接、TLS 或空响应等瞬时错误时，改用 IPv4、HTTP/1.1 和更长超时重试同一地址。
            print("常规下载失败，使用 IPv4 和 HTTP/1.1 重试。", file=sys.stderr)
            fallback_args = [
                str(downloader),
                "--ipv4", "--curl-retries", "8", "--curl-connect-timeout", "60",
                url, str(destination), digest or "", "", "curl", "http1.1", "3",
            ]
            subprocess.run(fallback_args, check=True, stdout=sys.stderr)
        elif result.returncode != 0:
            raise subprocess.CalledProcessError(result.returncode, args)

    with tempfile.TemporaryDirectory(prefix=".apt-deb-", dir=output.parent) as directory:
        work = Path(directory)
        gnupg = work / "gnupg"
        gnupg.mkdir(mode=0o700)
        release_url = f"{repository}/dists/{suite}"
        # 密钥由调用方明确指定；隔离密钥目录，不读写宿主机的 GnuPG 配置。
        download(key_url, work / "key")
        download(f"{release_url}/InRelease", work / "InRelease")
        # 把二进制或 armored 公钥转成当前验证专用的 keyring。
        subprocess.run(
            ["gpg", "--batch", "--yes", "--homedir", str(gnupg), "--dearmor",
             "--output", str(work / "keyring.gpg"), str(work / "key")],
            check=True, stdout=sys.stderr,
        )
        # 严格拆分 InRelease 为正文和独立签名块，确保解析内容与签名校验对象完全一致。
        release_text, signature_text = split_clearsigned_inrelease(
            (work / "InRelease").read_text(encoding="utf-8")
        )
        (work / "Release").write_text(release_text, encoding="utf-8")
        (work / "Release.gpg").write_text(signature_text, encoding="utf-8")
        # 只使用明确下载的密钥验证本次签名，不读取系统信任库；多密钥签名仓库允许未提供公钥的其他签名返回 NO_PUBKEY。
        verify = subprocess.run(
            ["gpgv", "--status-fd", "1", "--homedir", str(gnupg),
             "--keyring", str(work / "keyring.gpg"),
             str(work / "Release.gpg"), str(work / "Release")],
            capture_output=True, text=True, encoding="utf-8", errors="replace", check=False,
        )
        if verify.stderr:
            sys.stderr.write(verify.stderr)
        forbidden = {
            "BADSIG", "EXPSIG", "EXPKEYSIG", "REVKEYSIG",
            "NODATA", "UNEXPECTED", "FAILURE", "BADARMOR",
        }
        good_sigs = 0
        valid_sigs = 0
        no_pubkeys = 0
        for status_line in verify.stdout.splitlines():
            if not status_line:
                continue
            if not status_line.startswith("[GNUPG:] "):
                fail("gpgv 状态输出格式无效。")
            parts = status_line[len("[GNUPG:] "):].split()
            if not parts:
                continue
            tag, args = parts[0], parts[1:]
            if tag in forbidden:
                fail(f"InRelease 签名校验失败：{tag}。")
            if tag == "ERRSIG":
                # OpenPGP ERRSIG 第 6 个参数为错误码，仅在多密钥签名中允许 9 (NO_PUBKEY)。
                if len(args) < 6 or args[5] != "9":
                    fail("InRelease 存在无法验证的签名错误。")
            elif tag == "GOODSIG":
                good_sigs += 1
            elif tag == "VALIDSIG":
                valid_sigs += 1
            elif tag == "NO_PUBKEY":
                no_pubkeys += 1
        if good_sigs < 1 or valid_sigs != good_sigs:
            fail("InRelease 未通过指定官方公钥的有效签名验证。")
        if verify.returncode != 0 and not (verify.returncode == 2 and no_pubkeys >= 1):
            fail(f"InRelease 签名校验失败（gpgv 退出码 {verify.returncode}）。")
        # 签名通过后才解析索引；仓库声明有效期时，过期索引不能继续使用。
        release = fields(release_text)
        if "Valid-Until" in release:
            deadline = parsedate_to_datetime(release["Valid-Until"])
            if deadline is None or deadline.tzinfo is None:
                fail("签名索引的 Valid-Until 无效。")
            if deadline <= datetime.now(timezone.utc):
                fail("签名索引已超过 Valid-Until。")
        if suite not in (release.get("Suite"), release.get("Codename")):
            fail("签名索引与请求的 suite 不一致。")
        if component not in release.get("Components", release.get("Component", "")).split():
            fail("签名索引不包含请求的 component。")
        architectures = release.get("Architectures", release.get("Architecture", "")).split()
        indexes = {}

        def index_records(index_architecture):
            if index_architecture in indexes:
                return indexes[index_architecture]
            if index_architecture not in architectures:
                fail("签名索引不包含请求的架构。")
            # 优先选择 XZ、gzip 索引，最后使用明文；Release 可能记录未发布的明文摘要。
            index_name = f"{component}/binary-{index_architecture}/Packages"
            matches = []
            for index_path in (index_name + ".xz", index_name + ".gz", index_name):
                for line in release.get("SHA256", "").splitlines():
                    parts = line.split()
                    if len(parts) == 3 and parts[2] == index_path:
                        digest, size, name = parts
                        if not re.fullmatch(r"[0-9a-fA-F]{64}", digest) or not re.fullmatch(r"[1-9][0-9]*", size):
                            fail("Packages 的 SHA-256 或大小无效。")
                        matches.append((digest.lower(), int(size), name))
                if matches:
                    break
            if len(matches) != 1:
                fail("签名索引没有唯一的 Packages SHA-256 记录。")
            digest, size, name = matches[0]
            if release.get("Acquire-By-Hash", "").lower() == "yes":
                index_url = f"{release_url}/{name.rsplit('/', 1)[0]}/by-hash/SHA256/{digest}"
            else:
                index_url = f"{release_url}/{name}"
            index_file = work / f"Packages-{index_architecture}"
            download(index_url, index_file, digest)
            if index_file.stat().st_size != size:
                fail("Packages 大小与签名索引不一致。")
            index = index_file.read_bytes()
            if name.endswith(".xz"):
                index = lzma.decompress(index)
            elif name.endswith(".gz"):
                index = gzip.decompress(index)
            indexes[index_architecture] = re.split(r"\n\s*\n", index.decode("utf-8").strip())
            return indexes[index_architecture]

        staged_dir = work / "packages"
        if batch:
            staged_dir.mkdir()
        version = None
        for package, architecture, index_architecture in specs:
            # 仅匹配指定包名与架构，不回退到其他架构或较旧的软件包。
            candidates = {}
            for paragraph in index_records(index_architecture):
                if not paragraph:
                    continue
                item = fields(paragraph)
                if item.get("Package") != package or item.get("Architecture") != architecture:
                    continue
                candidate_version = item.get("Version", "")
                if (
                    not re.fullmatch(r"[0-9][0-9A-Za-z.+:~-]*", candidate_version)
                    or subprocess.run(["dpkg", "--validate-version", candidate_version], check=False).returncode != 0
                ):
                    fail("软件包版本无效。")
                identity = (item.get("Filename"), item.get("SHA256"), item.get("Size"))
                if candidate_version in candidates and candidates[candidate_version][0] != identity:
                    fail("同版本的软件包元数据存在冲突。")
                candidates[candidate_version] = (identity, item)
            if version is None:
                if not candidates:
                    fail(f"APT 仓库没有请求的软件包：{package}:{architecture}。")
                version = max(candidates, key=functools.cmp_to_key(compare_versions))
                if any(other != version and compare_versions(other, version) == 0 for other in candidates):
                    fail("APT 索引中的最高版本不唯一。")
            if version not in candidates:
                fail(f"{package}:{architecture} 缺少主包版本 {version}，不下载其他版本。")
            _, item = candidates[version]
            filename = item.get("Filename", "")
            digest = item.get("SHA256", "")
            size = item.get("Size", "")
            if (
                not (
                    filename.startswith("pool/")
                    or (batch and filename.startswith(f"dists/{suite}/{component}/binary-{index_architecture}/"))
                ) or not filename.endswith(".deb")
                or not re.fullmatch(r"[A-Za-z0-9/_.+~-]+", filename)
                or any(part in ("", ".", "..") for part in filename.split("/"))
                or not re.fullmatch(r"[0-9a-fA-F]{64}", digest)
                or not re.fullmatch(r"[1-9][0-9]*", size)
            ):
                fail("软件包路径、SHA-256 或大小无效。")
            # 通过原公共入口核对 SHA-256，再检查大小及 DEB 自身的三个身份字段。
            staged = staged_dir / f"{package}_{architecture}.deb" if batch else work / "package.deb"
            download(f"{repository}/{filename}", staged, digest)
            if staged.stat().st_size != int(size):
                fail("DEB 大小与官方索引不一致。")
            # 复用本地 DEB 校验入口，保留签名索引中三个字段的精确匹配。
            subprocess.run(
                [str(Path(script_dir).parent / "archive/check_deb_metadata.sh"),
                 str(staged), version, package, architecture],
                check=True,
            )

        if batch:
            # 所有包核验通过后一次交付，版本文件与 DEB 属于同一批次。
            (staged_dir / "version.txt").write_text(version + "\n", encoding="utf-8")
            if os.path.lexists(output):
                fail("批量下载的输出目录已存在。")
            os.replace(staged_dir, output)
        else:
            # 下载、摘要和身份检查全部成功后才替换输出，失败时保留已有文件。
            temporary_version = None
            try:
                with tempfile.NamedTemporaryFile(
                    mode="w", encoding="utf-8", prefix=".apt-version-", dir=version_file.parent, delete=False,
                ) as stream:
                    temporary_version = Path(stream.name)
                    stream.write(version + "\n")
                os.replace(staged, output)
                os.replace(temporary_version, version_file)
            finally:
                if temporary_version is not None:
                    temporary_version.unlink(missing_ok=True)
    print(version)


try:
    main()
except subprocess.CalledProcessError as exc:
    raise SystemExit(exc.returncode) from None
except (OSError, ValueError, lzma.LZMAError) as exc:
    fail(f"APT 下载或元数据处理失败：{exc}")
PY
