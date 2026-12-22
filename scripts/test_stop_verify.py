#!/usr/bin/env python3
"""scripts/stop_verify.py 的单元测试（纯 stdlib）。

用法：python scripts/test_stop_verify.py
"""

import io
import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import stop_verify  # noqa: E402


class FakeProc:
    def __init__(self, returncode=0, stdout="", stderr=""):
        self.returncode = returncode
        self.stdout = stdout
        self.stderr = stderr


class StopVerifyTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.cache = Path(self.tmp.name) / "cache" / "fp"
        self.log = Path(self.tmp.name) / "cache" / "log.txt"
        p1 = mock.patch.object(stop_verify, "CACHE_FILE", self.cache)
        p2 = mock.patch.object(stop_verify, "LOG_FILE", self.log)
        p1.start()
        p2.start()
        self.addCleanup(p1.stop)
        self.addCleanup(p2.stop)

    def run_main(self, payload, status=" M app/lib/a.dart\n", fp="fp1", runner=None):
        out = io.StringIO()
        with mock.patch.object(stop_verify, "code_changes", return_value=(status, fp)), \
             mock.patch.object(stop_verify, "other_flutter_running", return_value=False):
            rc = stop_verify.main(
                stream=io.StringIO(json.dumps(payload)),
                out=out,
                runner=runner or (lambda *a, **k: FakeProc(0, "ok")),
            )
        return rc, out.getvalue()

    def test_stop_hook_active_passes_without_running(self):
        called = []
        rc, text = self.run_main({"stop_hook_active": True}, runner=lambda *a, **k: called.append(1))
        self.assertEqual(rc, 0)
        self.assertEqual(text, "")
        self.assertEqual(called, [])

    def test_no_code_changes_passes_silently(self):
        called = []
        rc, text = self.run_main({}, status="", fp="", runner=lambda *a, **k: called.append(1))
        self.assertEqual(rc, 0)
        self.assertEqual(text, "")
        self.assertEqual(called, [])

    def test_pass_writes_fingerprint_and_skips_next_time(self):
        called = []

        def runner(*a, **k):
            called.append(1)
            return FakeProc(0, "✅ verify-done 通过（analyze 绿）。")

        rc, text = self.run_main({}, runner=runner)
        self.assertEqual((rc, text), (0, ""))
        self.assertEqual(len(called), 1)
        self.assertEqual(self.cache.read_text(encoding="utf-8"), "fp1")
        # 同一指纹第二次：不跑
        rc, text = self.run_main({}, runner=runner)
        self.assertEqual((rc, text), (0, ""))
        self.assertEqual(len(called), 1)

    def test_fail_blocks_with_reason_and_tail(self):
        log = "\n".join(f"line {i}" for i in range(40)) + "\nerror: undefined name"

        def runner(*a, **k):
            return FakeProc(1, log)

        rc, text = self.run_main({}, runner=runner)
        self.assertEqual(rc, 0)
        data = json.loads(text)
        self.assertEqual(data["decision"], "block")
        self.assertIn("flutter analyze", data["reason"])
        self.assertIn("error: undefined name", data["reason"])
        self.assertIn("work/tmp/stop-verify.log", data["reason"])
        self.assertFalse(self.cache.exists())

    def test_changed_fingerprint_reruns_after_pass(self):
        calls = []

        def runner(*a, **k):
            calls.append(1)
            return FakeProc(0, "ok")

        self.run_main({}, fp="fp1", runner=runner)
        self.run_main({}, fp="fp2", runner=runner)
        self.assertEqual(len(calls), 2)
        self.assertEqual(self.cache.read_text(encoding="utf-8"), "fp2")

    def test_timeout_passes_and_clears_cache(self):
        self.cache.parent.mkdir(parents=True, exist_ok=True)
        self.cache.write_text("stale-fp", encoding="utf-8")

        def runner(*a, **k):
            raise stop_verify.subprocess.TimeoutExpired(cmd="verify-done", timeout=280)

        rc, text = self.run_main({}, runner=runner)
        self.assertEqual((rc, text), (0, ""))
        self.assertFalse(self.cache.exists())

    def test_other_flutter_running_passes_without_running(self):
        called = []
        out = io.StringIO()
        with mock.patch.object(stop_verify, "code_changes", return_value=(" M x\n", "fp1")), \
             mock.patch.object(stop_verify, "other_flutter_running", return_value=True):
            rc = stop_verify.main(
                stream=io.StringIO("{}"), out=out, runner=lambda *a, **k: called.append(1)
            )
        self.assertEqual((rc, out.getvalue()), (0, ""))
        self.assertEqual(called, [])


class BashExeTest(unittest.TestCase):
    def test_finds_git_bash_not_wsl(self):
        exe = stop_verify.bash_exe()
        self.assertNotIn("system32", exe.lower())
        self.assertTrue(Path(exe).exists(), exe)


class FingerprintTest(unittest.TestCase):
    def test_real_git_repo_fingerprint_changes(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            stop_verify.run_git(["init", "-q"], root)
            stop_verify.run_git(["config", "user.email", "t@example.com"], root)
            stop_verify.run_git(["config", "user.name", "t"], root)
            (root / "app" / "lib").mkdir(parents=True)
            f = root / "app" / "lib" / "a.dart"
            f.write_text("void main() {}\n", encoding="utf-8")
            stop_verify.run_git(["add", "."], root)
            stop_verify.run_git(["commit", "-q", "-m", "init"], root)
            status, fp = stop_verify.code_changes(root)
            self.assertEqual((status, fp), ("", ""))
            f.write_text("void main() { print(1); }\n", encoding="utf-8")
            status, fp1 = stop_verify.code_changes(root)
            self.assertIn("app/lib/a.dart", status)
            self.assertTrue(fp1)
            # 未跟踪的代码文件也算改动，且内容变化会换指纹
            new = root / "app" / "test" / "b_test.dart"
            new.parent.mkdir(parents=True)
            new.write_text("// v1\n", encoding="utf-8")
            _, fp2 = stop_verify.code_changes(root)
            self.assertTrue(fp2)
            self.assertNotEqual(fp1, fp2)
            new.write_text("// v2\n", encoding="utf-8")
            _, fp3 = stop_verify.code_changes(root)
            self.assertNotEqual(fp2, fp3)


if __name__ == "__main__":
    unittest.main(verbosity=1)
