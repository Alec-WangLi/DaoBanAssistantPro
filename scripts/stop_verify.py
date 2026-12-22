#!/usr/bin/env python3
"""Stop hook 兜底门禁（由 scripts/stop-verify.sh 调用；纯 stdlib，可单测）。

规则：
- 输入是 Stop hook 的 JSON（stdin）。`stop_hook_active` 为真 → 直接放行（防循环）。
- 仓库里没有未提交的代码改动（app/lib app/test app/android app/tool app/shaders）→ 放行。
- 改动指纹（porcelain + git diff HEAD + 未跟踪文件内容哈希）与上次通过时相同 → 放行（不重复跑）。
- 否则跑 `bash scripts/verify-done.sh`（轻量 flutter analyze，日志落 work/tmp/stop-verify.log）：
  - 通过 → 记指纹，静默放行；
  - 失败 → stdout 输出 {"decision":"block","reason":...}，让主会话修完再停。
- 检测到别的 flutter_tester 进程在跑 → 放行（不在别人跑测试时插一脚）；
  只有 dart.exe / dartvm（IDE 的 Dart 语言服务常驻）不避让，只提示一句、照常校验。

只读：除 work/tmp/ 下的日志与指纹外不改任何文件。
"""

import hashlib
import json
import os
import subprocess
import sys
from pathlib import Path

CODE_PATHS = ["app/lib", "app/test", "app/android", "app/tool", "app/shaders"]
ROOT = Path(__file__).resolve().parent.parent
CACHE_FILE = ROOT / "work" / "tmp" / "stop-verify.fingerprint"
LOG_FILE = ROOT / "work" / "tmp" / "stop-verify.log"
MAX_TAIL_CHARS = 1500
TAIL_LINES = 25
VERIFY_TIMEOUT = 280


def read_payload(stream) -> dict:
    """读 Stop hook 的 JSON。优先走二进制 buffer 按 UTF-8 解码，避免非 UTF-8 locale 下解码失败。"""
    try:
        buf = getattr(stream, "buffer", None)
        raw = buf.read() if buf is not None else stream.read()
        if isinstance(raw, (bytes, bytearray)):
            text = bytes(raw).decode("utf-8", "replace")
        else:
            text = raw or ""
        data = json.loads(text or "{}")
        return data if isinstance(data, dict) else {}
    except Exception:
        return {}


def run_git(args, root=ROOT):
    try:
        proc = subprocess.run(
            ["git", "--no-pager"] + args,
            cwd=str(root),
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
        )
        return proc.returncode, proc.stdout or ""
    except Exception:
        return 1, ""


def code_changes(root=ROOT):
    """返回 (porcelain 文本, 指纹)。没有代码改动时 porcelain 为空串。"""
    paths = ["--"] + CODE_PATHS
    rc, status = run_git(["status", "--porcelain"] + paths, root)
    if rc != 0 or not status.strip():
        return "", ""
    h = hashlib.sha256()
    h.update(status.encode("utf-8"))
    _, diff = run_git(["diff", "HEAD"] + paths, root)
    h.update(diff.encode("utf-8"))
    # 未跟踪文件不在 diff HEAD 里，单独按内容哈希
    rc_u, untracked = run_git(["ls-files", "-o", "--exclude-standard"] + paths, root)
    if rc_u == 0:
        for rel in sorted(line.strip() for line in untracked.splitlines() if line.strip()):
            fp = Path(root) / rel
            try:
                if fp.is_file():
                    h.update(rel.encode("utf-8"))
                    h.update(hashlib.sha256(fp.read_bytes()).hexdigest().encode("ascii"))
            except Exception:
                h.update(rel.encode("utf-8"))
    return status, h.hexdigest()


def invalidate_cache():
    """改动又发生 / 门禁失败时清掉指纹，避免下次误跳过。"""
    try:
        CACHE_FILE.unlink()
    except FileNotFoundError:
        pass
    except Exception:
        pass


def write_cache(fingerprint: str):
    CACHE_FILE.parent.mkdir(parents=True, exist_ok=True)
    CACHE_FILE.write_text(fingerprint, encoding="utf-8")


def cached_ok(fingerprint: str) -> bool:
    try:
        return CACHE_FILE.read_text(encoding="utf-8").strip() == fingerprint
    except Exception:
        return False


def other_flutter_running(runner=None) -> bool:
    """同一台机器不许并发跑 flutter test。

    只有出现 flutter_tester（真正在跑测试）才硬避让；
    仅见 dart.exe / dartvm（IDE 的 Dart 语言服务常驻）不避让，只向 stderr 提示一句、照常校验。
    """
    if os.name != "nt":
        return False
    runner = runner or subprocess.run
    try:
        proc = runner(
            ["tasklist"],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=15,
        )
        out = (proc.stdout or "").lower()
    except Exception:
        return False
    if "flutter_tester" in out:
        print("stop-verify: 检测到 flutter_tester 在跑，避让放行。", file=sys.stderr)
        return True
    if ("dart.exe" in out) or ("dartvm" in out):
        print("stop-verify: 检测到 dart 进程但无 flutter_tester，继续校验。", file=sys.stderr)
    return False


def tail_text(text: str) -> str:
    lines = text.splitlines()
    tail = "\n".join(lines[-TAIL_LINES:])
    if len(tail) > MAX_TAIL_CHARS:
        tail = "…" + tail[-MAX_TAIL_CHARS:]
    return tail


def bash_exe() -> str:
    """找 Git for Windows 的 bash。

    Windows 上直接调 `bash` 可能命中 System32\\bash.exe（WSL）——它看不懂 `C:/...` 路径，
    也会被 git 检出的 CRLF 脚本噎住（实测报 `$'\\r': command not found`）。
    优先从 `git --exec-path` 反推 Git 安装根目录；找不到才退回 PATH 上的 bash。
    """
    try:
        proc = subprocess.run(
            ["git", "--exec-path"],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=10,
        )
        if proc.returncode == 0 and proc.stdout.strip():
            git_root = Path(proc.stdout.strip()).parents[2]
            for rel in ("usr/bin/bash.exe", "bin/bash.exe", "usr/bin/bash"):
                cand = git_root / rel
                if cand.exists():
                    return str(cand)
    except Exception:
        pass
    for cand in (
        Path(r"C:\Program Files\Git\usr\bin\bash.exe"),
        Path(r"C:\Program Files\Git\bin\bash.exe"),
    ):
        if cand.exists():
            return str(cand)
    import shutil

    found = shutil.which("bash")
    if found and "system32" not in found.lower():
        return found
    return "bash"


def run_verify(root=ROOT, runner=None):
    """跑 verify-done.sh（轻量 analyze），把输出落盘，返回 (ok, 日志文本)。"""
    runner = runner or subprocess.run
    LOG_FILE.parent.mkdir(parents=True, exist_ok=True)
    proc = runner(
        [bash_exe(), "scripts/verify-done.sh"],
        cwd=str(root),
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        timeout=VERIFY_TIMEOUT,
    )
    log = (proc.stdout or "") + (("\n" + proc.stderr) if proc.stderr else "")
    try:
        LOG_FILE.write_text(log, encoding="utf-8")
    except Exception:
        pass
    return proc.returncode == 0, log


def main(stream=None, out=None, runner=None) -> int:
    stream = stream or sys.stdin
    out = out or sys.stdout
    payload = read_payload(stream)
    if payload.get("stop_hook_active"):
        return 0

    status, fingerprint = code_changes()
    if not fingerprint:
        invalidate_cache()
        return 0
    if cached_ok(fingerprint):
        return 0
    if other_flutter_running():
        return 0

    try:
        ok, log = run_verify(runner=runner)
    except subprocess.TimeoutExpired:
        print("stop-verify: verify-done 超时，放行并清指纹。", file=sys.stderr)
        invalidate_cache()
        return 0
    except Exception as exc:
        print(f"stop-verify: 无法运行 verify-done（{exc}），放行。", file=sys.stderr)
        invalidate_cache()
        return 0

    if ok:
        write_cache(fingerprint)
        return 0

    invalidate_cache()
    reason = (
        "Stop 门禁：未提交的代码改动没通过 `bash scripts/verify-done.sh`（flutter analyze）。"
        "修完再结束；如果这次改动确实不该验（例如别人未完成的半成品），在回复里向用户说明。\n"
        "--- 日志尾部 ---\n"
        + tail_text(log)
        + "\n--- 完整日志：work/tmp/stop-verify.log ---"
    )
    try:
        out.write(json.dumps({"decision": "block", "reason": reason}, ensure_ascii=False))
    except UnicodeEncodeError:
        # 非 UTF-8 终端（cp936/cp1252 等）：回退成 ASCII 转义，JSON 语义不变
        out.write(json.dumps({"decision": "block", "reason": reason}, ensure_ascii=True))
    out.write("\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
