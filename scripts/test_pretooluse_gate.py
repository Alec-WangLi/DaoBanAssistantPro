#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""pretooluse-gate.sh / pretooluse_gate.py 的测试（纯 stdlib，python / python3 都能跑）。

用法：python scripts/test_pretooluse_gate.py

两层：
1. 分类器（pretooluse_gate.classify）：哪些命令该触发门禁、哪些不该；
2. 包装脚本端到端：在临时目录里放一份脚本 + 桩 verify-done.sh / consolidate-memory.sh，
   按 Claude Code PreToolUse 的 stdin JSON 格式喂进去，断言退出码与调用记录。
"""
from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

# Windows 上 python 的 subprocess 用裸 "bash" 会解析到 System32 里的 WSL bash
# （环境变量不互通、路径是 /mnt/c），与 Claude Code 实际调用的 Git Bash 不是同一个。
# 优先显式用 Git Bash；其他平台回落到 PATH 上的 bash。
_GIT_BASH = Path(r"C:\Program Files\Git\bin\bash.exe")
BASH = str(_GIT_BASH) if _GIT_BASH.exists() else (shutil.which("bash") or "bash")

ROOT = Path(__file__).resolve().parent.parent
SCRIPTS = ROOT / "scripts"
sys.path.insert(0, str(SCRIPTS))

import pretooluse_gate  # noqa: E402  （实现没写之前这里 ImportError，测试先红）


def payload(command: str) -> str:
    return json.dumps(
        {
            "session_id": "test",
            "hook_event_name": "PreToolUse",
            "tool_name": "Bash",
            "tool_input": {"command": command},
        },
        ensure_ascii=False,
    )


class ClassifierTests(unittest.TestCase):
    def classify(self, cmd: str):
        return pretooluse_gate.classify(cmd)

    def test_plain_commands_are_ignored(self):
        for cmd in [
            "echo hi",
            "ls -la",
            "git status --short",
            "git log --oneline -8 && git tag | tail -5 && git status --short",
            "git tag",
            "git tag -l 'v*'",
            "git tag --list",
            "git tag --sort=-v:refname | head -6",
            "grep -rn \"git commit\" docs",
            "echo 'git tag v1.0.0'",
            "",
        ]:
            with self.subTest(cmd=cmd):
                self.assertEqual(self.classify(cmd), [])

    def test_git_commit(self):
        for cmd in [
            "git commit -m x",
            "  git commit -m x",
            "FOO=1 BAR='a b' git commit -m x",
            "cd \"C:/repo\" && git commit -m x",
            "git add a\ngit commit -m x\ngit push",
            "git -C repo commit -m x",
            "git commit -m \"$(cat <<'EOF'\nhello\nEOF\n)\"",
            "git commit -m x 2>&1 | tail -3",
            "git commit -m 'x && git tag y'",
        ]:
            with self.subTest(cmd=cmd):
                self.assertEqual(self.classify(cmd), ["commit"])

    def test_git_tag_creation(self):
        for cmd in [
            "git tag v1.2.3",
            "git tag -a v1.2.3 -m 'release'",
            "cd \"C:/repo\" && git tag v1.2.3",
            "git tag -m 'msg' v1.2.3",
        ]:
            with self.subTest(cmd=cmd):
                self.assertEqual(self.classify(cmd), ["tag"])

    def test_heredoc_body_is_not_a_command(self):
        cmd = "cat > work/x.sh <<'EOF'\ngit commit -m x\ngit tag v9.9.9\nEOF\npython work/x.sh"
        self.assertEqual(self.classify(cmd), [])

    def test_commit_after_heredoc_triggers(self):
        # 2026-12-21 真踩：B 批自己的提交就是「heredoc 写提交信息 → git commit -F」，
        # 钩子没触发。strip_heredocs 把正文删成空行，留下的 `\n\n\n` 被 shlex 并成一个
        # 含换行的 token，`_simple_commands` 不认它，于是 cat 与 git commit 被当成同一条命令。
        for cmd in [
            "cat > work/tmp/msg.txt <<'EOF'\nchore: msg\nEOF\ngit commit -F work/tmp/msg.txt",
            "cat > work/tmp/msg.txt <<'EOF'\nchore: msg\nEOF\n\ngit commit -F work/tmp/msg.txt",
            "python - <<'PY'\nprint(1)\nPY\ngit commit -F work/tmp/msg.txt",
            "git add a &&\ngit commit -m x",
            "git add a;\ngit commit -m x",
            "git add a\n\ngit commit -m x",
        ]:
            with self.subTest(cmd=cmd):
                self.assertEqual(self.classify(cmd), ["commit"])

    def test_tag_after_heredoc_triggers(self):
        cmd = "cat > notes.txt <<'EOF'\nv1.2.3\nEOF\ngit tag -a v1.2.3 -F notes.txt"
        self.assertEqual(self.classify(cmd), ["tag"])

    def test_tag_listing_after_heredoc_stays_quiet(self):
        cmd = "cat > notes.txt <<'EOF'\nx\nEOF\ngit tag -l"
        self.assertEqual(self.classify(cmd), [])

    def test_here_string_is_not_a_heredoc(self):
        # `<<<` 是 here-string，不是 heredoc：不能把后面的行吞进「正文」。
        for cmd in [
            "grep x <<< 'a'\ngit commit -m x",
            "cat <<< hello && git commit -m x",
            "grep x <<< 'a'\ngit tag v1.2.3",
        ]:
            with self.subTest(cmd=cmd):
                self.assertIn(
                    "commit" if "commit" in cmd else "tag", self.classify(cmd)
                )

    def test_commit_and_tag_together(self):
        self.assertEqual(self.classify("git commit -m x && git tag v1.2.3"), ["commit", "tag"])


class WrapperTests(unittest.TestCase):
    """端到端：真跑 bash + 包装脚本，verify-done / consolidate-memory 用桩替换。"""

    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="pretooluse-gate-test-"))
        self.addCleanup(shutil.rmtree, self.tmp, True)
        scripts = self.tmp / "scripts"
        scripts.mkdir(parents=True)
        for name in ("pretooluse-gate.sh", "pretooluse_gate.py"):
            shutil.copy2(SCRIPTS / name, scripts / name)
        # 桩把调用记录写到 cwd 下的相对路径 calls.log —— 不能传 Windows 绝对路径给
        # bash（反斜杠会被当转义吃掉）。退出码直接写进桩文件，不靠环境变量传
        # （WSL bash 与 Windows 进程之间环境变量不互通，踩过）。
        self.log = self.tmp / "calls.log"
        self._write_stub(
            "consolidate-memory.sh",
            '#!/usr/bin/env bash\n'
            'echo "consolidate-memory $*" >> calls.log\n'
            'echo "STUB-CONSOLIDATE"\n'
            'exit 0\n',
        )
        self.wrapper = scripts / "pretooluse-gate.sh"

    def _write_stub(self, name: str, content: str):
        p = self.tmp / "scripts" / name
        p.write_text(content, encoding="utf-8", newline="\n")

    def _write_verify_stub(self, exit_code: int):
        self._write_stub(
            "verify-done.sh",
            '#!/usr/bin/env bash\n'
            'echo "verify-done $*" >> calls.log\n'
            'echo "STUB-VERIFY-OUT line1"\n'
            'echo "STUB-VERIFY-ERR" >&2\n'
            f'exit {exit_code}\n',
        )

    def _run(self, stdin_text: str, verify_exit: int = 0):
        self._write_verify_stub(verify_exit)
        if self.log.exists():
            self.log.unlink()
        # Git Bash 不认 Windows 绝对路径（反斜杠会被吃掉），用相对路径从临时目录调。
        r = subprocess.run(
            [BASH, "scripts/pretooluse-gate.sh"],
            input=stdin_text,
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            cwd=str(self.tmp),
        )
        calls = self.log.read_text(encoding="utf-8") if self.log.exists() else ""
        return r, calls

    def test_ordinary_command_does_not_run_anything(self):
        r, calls = self._run(payload("echo hi"))
        self.assertEqual(r.returncode, 0)
        self.assertEqual(calls, "")
        self.assertEqual(r.stdout, "")

    def test_git_commit_runs_verify_done_full(self):
        r, calls = self._run(payload("git commit -m x"))
        self.assertEqual(r.returncode, 0)
        self.assertEqual(calls.strip(), "verify-done --full")
        self.assertIn("STUB-VERIFY-OUT", r.stdout)

    def test_git_commit_failure_blocks_with_exit_2(self):
        r, calls = self._run(payload("git commit -m x"), verify_exit=1)
        self.assertEqual(r.returncode, 2)
        self.assertEqual(calls.strip(), "verify-done --full")
        self.assertIn("STUB-VERIFY-OUT", r.stderr)
        self.assertIn("STUB-VERIFY-ERR", r.stderr)

    def test_git_tag_runs_verify_done_and_consolidate(self):
        r, calls = self._run(payload("git tag v1.2.3"))
        self.assertEqual(r.returncode, 0)
        self.assertEqual(calls.splitlines(), ["verify-done --full", "consolidate-memory "])

    def test_git_tag_failure_blocks_and_skips_consolidate(self):
        r, calls = self._run(payload("git tag v1.2.3"), verify_exit=1)
        self.assertEqual(r.returncode, 2)
        self.assertEqual(calls.strip(), "verify-done --full")

    def test_git_tag_listing_does_not_trigger(self):
        r, calls = self._run(payload("git tag --sort=-v:refname | head -6"))
        self.assertEqual(r.returncode, 0)
        self.assertEqual(calls, "")

    def test_chinese_commit_message_triggers(self):
        # Windows 上 stdin 默认按控制台代码页解码，中文提交信息必须照样识别出来。
        r, calls = self._run(payload('git commit -m "fix: 中文提交信息"'))
        self.assertEqual(r.returncode, 0)
        self.assertEqual(calls.strip(), "verify-done --full")

    def test_cd_and_commit_triggers(self):
        r, calls = self._run(payload('cd "C:/repo" && git commit -m x'))
        self.assertEqual(r.returncode, 0)
        self.assertEqual(calls.strip(), "verify-done --full")

    def test_malformed_stdin_does_not_block(self):
        r, calls = self._run("not json at all")
        self.assertEqual(r.returncode, 0)
        self.assertEqual(calls, "")

    def test_commit_after_heredoc_runs_verify_done(self):
        # 端到端回归：先 heredoc 写提交信息、再 git commit -F，必须真的跑门禁。
        cmd = (
            "cd \"C:/repo\" && cat > work/tmp/msg.txt <<'EOF'\n"
            "chore: msg\n\n"
            "- git add / git commit / git push 各查退出码\n"
            "EOF\n"
            "git commit -F work/tmp/msg.txt 2>&1 | tail -30; echo \"commit rc=${PIPESTATUS[0]}\""
        )
        r, calls = self._run(payload(cmd))
        self.assertEqual(r.returncode, 0)
        self.assertEqual(calls.strip(), "verify-done --full")


if __name__ == "__main__":
    unittest.main(verbosity=2)
