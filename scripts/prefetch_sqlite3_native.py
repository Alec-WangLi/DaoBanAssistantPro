#!/usr/bin/env python3
"""把 sqlite3 包构建钩子要下载的预编译库，预取进钩子的共享缓存目录。

为什么需要
----------
Flutter 3.47 的 native assets 构建会跑 `sqlite3` 包的构建钩子
（`lib/src/hook/compile/description.dart` 的 `PrecompiledFromGithubAssets`），
它从 GitHub Releases 下载 `libsqlite3.<arch>.<os>.so`。共享 CI runner 的出口 IP
偶发被 GitHub 限流返回 403，整个 `flutter test` / `flutter build` 就在「构建原生
资产」这一步失败（同一次 run 里 API 30/36 成功、API 26 与 visual-invariants 403
就是这种间歇性，不是代码问题）。

钩子自己的缓存约定（读自 sqlite3 3.9.3 源码）：
  <app>/.dart_tool/hooks_runner/shared/sqlite3/build/download-<sha256 前 8 位>/<库文件名>
其中哈希是 `lib/src/hook/asset_hashes.dart` 里该文件的 sha256；钩子发现目标文件
已存在且 sha256 一致，「We can reuse the file!」直接复用、不再联网。

本脚本按同一约定预取：目标已存在且哈希一致就跳过；否则带 GITHUB_TOKEN 鉴权 +
重试直链下载，直链仍失败则走 GitHub API 的 release asset 端点兜底，校验 sha256
后原子落盘。本地 Windows 与 Android 正式包不依赖它（只进 CI），不修改 pubspec、
不改 App 行为。

用法（在 CI 里先 `flutter pub get` 生成 package_config.json）：
  python3 scripts/prefetch_sqlite3_native.py linux-x64
  python3 scripts/prefetch_sqlite3_native.py linux-x64 android-x64
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import sys
import time
import urllib.parse
import urllib.request
from pathlib import Path

# 目标（CI 用到的）→ (GitHub release 里的资产文件名, 钩子落盘的库文件名)
TARGETS: dict[str, tuple[str, str]] = {
    "linux-x64": ("libsqlite3.x64.linux.so", "libsqlite3.so"),
    "linux-arm64": ("libsqlite3.arm64.linux.so", "libsqlite3.so"),
    "android-x64": ("libsqlite3.x64.android.so", "libsqlite3.so"),
    "android-arm64": ("libsqlite3.arm64.android.so", "libsqlite3.so"),
}

REPO_ROOT = Path(__file__).resolve().parent.parent
APP_DIR = REPO_ROOT / "app"
RELEASE_REPO = "simolus3/sqlite3.dart"
USER_AGENT = "shiftassistantpro-sqlite3-prefetch/1"


class _StripAuthOnCrossHostRedirect(urllib.request.HTTPRedirectHandler):
    """跨主机重定向时去掉 Authorization（GitHub 会 302 到带签名的下载域名）。

    签名 URL 不需要也不应带我们的 token；同主机重定向保留。
    """

    def redirect_request(self, req, fp, code, msg, headers, newurl):
        new = super().redirect_request(req, fp, code, msg, headers, newurl)
        if new is not None:
            old_host = urllib.parse.urlsplit(req.full_url).netloc
            new_host = urllib.parse.urlsplit(newurl).netloc
            if old_host != new_host:
                for headers_dict in (new.headers, new.unredirected_hdrs):
                    for key in [k for k in headers_dict if k.lower() == "authorization"]:
                        del headers_dict[key]
        return new


_OPENER = urllib.request.build_opener(_StripAuthOnCrossHostRedirect())


def _fail(msg: str) -> None:
    print(f"prefetch_sqlite3_native: {msg}", file=sys.stderr)
    raise SystemExit(1)


def _find_sqlite3_package(app_dir: Path) -> Path:
    cfg_path = app_dir / ".dart_tool" / "package_config.json"
    if not cfg_path.is_file():
        _fail(f"找不到 {cfg_path} —— 先跑 `flutter pub get`")
    try:
        cfg = json.loads(cfg_path.read_text(encoding="utf-8"))
    except (OSError, ValueError) as e:
        _fail(f"解析 {cfg_path} 失败：{e}")
    for pkg in cfg.get("packages", []):
        if pkg.get("name") != "sqlite3":
            continue
        root_uri = pkg.get("rootUri", "")
        parsed = urllib.parse.urlparse(root_uri)
        if parsed.scheme == "file":
            pkg_dir = Path(urllib.request.url2pathname(parsed.path))
        else:
            pkg_dir = (cfg_path.parent / root_uri).resolve()
        if not pkg_dir.is_dir():
            _fail(f"package_config.json 里的 sqlite3 目录不存在：{pkg_dir}")
        return pkg_dir
    _fail("package_config.json 里没有 sqlite3 包 —— 它应该在 dev_dependencies 里")


def _read_package_version(pkg_dir: Path) -> str:
    pubspec = pkg_dir / "pubspec.yaml"
    try:
        m = re.search(
            r"^version:\s*([^\s#]+)",
            pubspec.read_text(encoding="utf-8"),
            re.MULTILINE,
        )
    except OSError as e:
        _fail(f"读 {pubspec} 失败：{e}")
    if not m:
        _fail(f"{pubspec} 里没有 version:")
    return m.group(1).strip().strip("'\"")


def _read_asset_hashes(pkg_dir: Path) -> dict[str, str]:
    src_path = pkg_dir / "lib" / "src" / "hook" / "asset_hashes.dart"
    try:
        src = src_path.read_text(encoding="utf-8")
    except OSError as e:
        _fail(f"读 {src_path} 失败：{e}")
    return dict(re.findall(r"'([^']+)':\s*'([0-9a-f]{64})'", src))


def _http_get(url: str, token: str | None, accept: str | None, timeout: float = 60.0) -> bytes:
    req = urllib.request.Request(url)
    req.add_header("User-Agent", USER_AGENT)
    if accept:
        req.add_header("Accept", accept)
    if token:
        req.add_header("Authorization", f"Bearer {token}")
    with _OPENER.open(req, timeout=timeout) as resp:
        return resp.read()


def _with_retries(label: str, fn, attempts: int, delays=(1.0, 3.0, 6.0)):
    errors: list[str] = []
    for i in range(attempts):
        try:
            return fn()
        except Exception as e:  # noqa: BLE001 - 网络层所有异常都要重试并汇总报告
            errors.append(f"{type(e).__name__}: {e}")
            print(
                f"  [{label}] 第 {i + 1}/{attempts} 次失败：{errors[-1]}",
                file=sys.stderr,
            )
            if i + 1 < attempts:
                time.sleep(delays[min(i, len(delays) - 1)])
    raise RuntimeError(f"{label} 重试 {attempts} 次仍失败：{' | '.join(errors)}")


def _ok_existing(path: Path, expected: str) -> bool:
    if not path.is_file():
        return False
    try:
        return hashlib.sha256(path.read_bytes()).hexdigest() == expected
    except OSError:
        return False


def _download(version: str, asset_name: str, token: str | None, attempts: int) -> bytes:
    direct_url = (
        f"https://github.com/{RELEASE_REPO}/releases/download/"
        f"sqlite3-{version}/{asset_name}"
    )
    try:
        return _with_retries(
            f"GitHub Releases 直链 {asset_name}",
            lambda: _http_get(direct_url, token, None),
            attempts,
        )
    except RuntimeError as direct_err:
        print(
            f"  直链下载失败，改用 GitHub API release asset 端点兜底：{direct_err}",
            file=sys.stderr,
        )

    api_url = f"https://api.github.com/repos/{RELEASE_REPO}/releases/tags/sqlite3-{version}"
    release_raw = _with_retries(
        f"GitHub API release {version}",
        lambda: _http_get(api_url, token, "application/vnd.github+json"),
        attempts,
    )
    try:
        release = json.loads(release_raw)
    except ValueError as e:
        raise RuntimeError(f"GitHub API release 响应不是 JSON：{e}") from e
    asset = next(
        (a for a in release.get("assets", []) if a.get("name") == asset_name), None
    )
    if asset is None or not asset.get("url"):
        raise RuntimeError(
            f"release sqlite3-{version} 的 assets 里找不到 {asset_name}"
        )
    return _with_retries(
        f"GitHub API asset {asset_name}",
        lambda: _http_get(asset["url"], token, "application/octet-stream"),
        attempts,
    )


def ensure_target(
    app_dir: Path,
    pkg_dir: Path,
    version: str,
    hashes: dict[str, str],
    target: str,
    token: str | None,
    attempts: int,
) -> None:
    asset_name, out_name = TARGETS[target]
    expected = hashes.get(asset_name)
    if not expected:
        _fail(
            f"asset_hashes.dart 里没有 {asset_name} 的哈希 —— sqlite3 {version} 的钩子布局变了？"
        )
    out = (
        app_dir
        / ".dart_tool"
        / "hooks_runner"
        / "shared"
        / "sqlite3"
        / "build"
        / f"download-{expected[:8]}"
        / out_name
    )
    if _ok_existing(out, expected):
        print(f"sqlite3 {version} {asset_name}: 已存在且哈希一致，跳过（{out}）")
        return

    print(f"sqlite3 {version} {asset_name}: 开始预取 → {out}")
    data = _download(version, asset_name, token, attempts)
    actual = hashlib.sha256(data).hexdigest()
    if actual != expected:
        _fail(
            f"{asset_name} 哈希不一致：下载到 {actual}，asset_hashes.dart 期望 {expected}"
        )
    out.parent.mkdir(parents=True, exist_ok=True)
    tmp = out.with_name(out.name + ".tmp")
    tmp.write_bytes(data)
    os.replace(tmp, out)
    print(f"sqlite3 {version} {asset_name}: 已下载并校验 {actual[:12]}… → {out}")


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument(
        "targets",
        nargs="*",
        default=["linux-x64"],
        help=f"要预取的目标：{', '.join(TARGETS)}（默认 linux-x64）",
    )
    parser.add_argument(
        "--app-dir",
        type=Path,
        default=APP_DIR,
        help=f"App 目录（默认 {APP_DIR}）",
    )
    parser.add_argument("--attempts", type=int, default=4, help="每种方式的尝试次数")
    args = parser.parse_args(argv)

    for target in args.targets:
        if target not in TARGETS:
            _fail(f"未知目标 {target}；可选：{', '.join(TARGETS)}")

    app_dir: Path = args.app_dir
    pkg_dir = _find_sqlite3_package(app_dir)
    version = _read_package_version(pkg_dir)
    hashes = _read_asset_hashes(pkg_dir)
    token = os.environ.get("GITHUB_TOKEN", "").strip() or None
    print(
        f"sqlite3 {version}（{pkg_dir}），GITHUB_TOKEN={'有' if token else '无'}，"
        f"目标：{', '.join(args.targets)}"
    )
    for target in args.targets:
        ensure_target(app_dir, pkg_dir, version, hashes, target, token, args.attempts)
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
