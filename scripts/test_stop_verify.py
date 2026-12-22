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


class AsciiOnlyOut:
    """模拟非 UTF-8 终端：写入非 ASCII 字符时抛 UnicodeEncodeError。"""

    def __init__(self):
        self.parts = []

    def write(self, s):
        s.encode("ascii")
        self.parts.append(s)
        return len(s)

    def getvalue(self):
        return "".join(self.parts)


class ReadPayloadTest(unittest.TestCase):
    def test_reads_utf8_bytes_via_buffer_under_non_utf8_locale(self):
        raw = json.dumps(
            {"stop_hook_active": True, "note": "中文备注"}, ensure_ascii=False
        ).encode("utf-8")
        # 文本层按 cp1252 解码会炸；应走 .buffer 按 UTF-8 解码
        stream = io.TextIOWrapper(io.BytesIO(raw), encoding="cp1252")
        self.assertEqual(
            stop_verify.read_payload(stream),
            {"stop_hook_active": True, "note": "中文备注"},
        )

    def test_accepts_raw_bytes_stream(self):
        raw = json.dumps({"stop_hook_active": True, "note": "中文"}, ensure_ascii=False).encode("utf-8")
        self.assertEqual(stop_verify.read_payload(io.BytesIO(raw)), {"stop_hook_active": True, "note": "中文"})

    def test_invalid_payload_falls_back_to_empty_dict(self):
        self.assertEqual(stop_verify.read_payload(io.StringIO("not json")), {})


class OutputEncodingTest(unittest.TestCase):
    def _run_fail(self, out):
        with mock.patch.object(stop_verify, "code_changes", return_value=(" M x\n", "fp-x")), \
             mock.patch.object(stop_verify, "other_flutter_running", return_value=False):
            rc = stop_verify.main(
                stream=io.StringIO("{}"),
                out=out,
                runner=lambda *a, **k: FakeProc(1, "line\nerror: 未定义的名字"),
            )
        return rc

    def test_block_output_falls_back_to_ascii_escapes(self):
        ref = io.StringIO()
        self._run_fail(ref)
        expected = json.loads(ref.getvalue())

        ascii_out = AsciiOnlyOut()
        rc = self._run_fail(ascii_out)
        self.assertEqual(rc, 0)
        raw = ascii_out.getvalue()
        raw.encode("ascii")  # 纯 ASCII
        self.assertEqual(json.loads(raw), expected)


class OtherFlutterRunningTest(unittest.TestCase):
    def _call(self, tasklist_out):
        err = io.StringIO()
        with mock.patch.object(stop_verify.os, "name", "nt"), \
             mock.patch.object(stop_verify.sys, "stderr", err):
            res = stop_verify.other_flutter_running(
                runner=lambda *a, **k: FakeProc(0, tasklist_out)
            )
        return res, err.getvalue()

    def test_only_dart_exe_does_not_avoid_and_hints(self):
        res, err = self._call("dart.exe 1234 Console 1 10,000 K")
        self.assertFalse(res)
        self.assertIn("dart", err)
        self.assertIn("继续校验", err)

    def test_only_dartvm_does_not_avoid(self):
        res, err = self._call("dartvm.exe 4321 Console 1 10,000 K")
        self.assertFalse(res)
        self.assertIn("继续校验", err)

    def test_flutter_tester_avoids_and_hints(self):
        res, err = self._call("flutter_tester.exe 5678 Console 1 10,000 K")
        self.assertTrue(res)
        self.assertIn("flutter_tester", err)
        self.assertIn("避让", err)

    def test_dart_plus_flutter_tester_still_avoids(self):
        res, _ = self._call("dart.exe 1 Console\ndartvm.exe 2 Console\nflutter_tester 3 Console")
        self.assertTrue(res)

    def test_no_relevant_process_does_not_avoid(self):
        res, _ = self._call("explorer.exe 100 Console 1 50,000 K")
        self.assertFalse(res)

    def test_tasklist_failure_does_not_avoid(self):
        with mock.patch.object(stop_verify.os, "name", "nt"):
            res = stop_verify.other_flutter_running(
                runner=lambda *a, **k: (_ for _ in ()).throw(OSError("no tasklist"))
            )
        self.assertFalse(res)


class MainWithRealProcessCheckTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        p1 = mock.patch.object(stop_verify, "CACHE_FILE", Path(self.tmp.name) / "fp")
        p2 = mock.patch.object(stop_verify, "LOG_FILE", Path(self.tmp.name) / "log.txt")
        p1.start(); p2.start()
        self.addCleanup(p1.stop); self.addCleanup(p2.stop)

    def _run_main(self, tasklist_out):
        cmds = []

        def fake_run(cmd, *a, **k):
            cmds.append(cmd)
            if cmd == ["tasklist"]:
                return FakeProc(0, tasklist_out)
            if cmd and cmd[0] == "git":
                return FakeProc(0, "")
            return FakeProc(0, "ok")

        out = io.StringIO()
        err = io.StringIO()
        with mock.patch.object(stop_verify, "code_changes", return_value=(" M x\n", "fp-real")), \
             mock.patch.object(stop_verify.os, "name", "nt"), \
             mock.patch.object(stop_verify.subprocess, "run", side_effect=fake_run), \
             mock.patch.object(stop_verify.sys, "stderr", err):
            rc = stop_verify.main(stream=io.StringIO("{}"), out=out)
        return rc, out.getvalue(), err.getvalue(), cmds

    def test_only_dart_exe_still_runs_verify(self):
        rc, _text, err, cmds = self._run_main("dart.exe 1234 Console 1 10,000 K")
        self.assertEqual(rc, 0)
        self.assertIn("继续校验", err)
        self.assertTrue(any(c and str(c[-1]).endswith("verify-done.sh") for c in cmds))
        self.assertTrue((Path(self.tmp.name) / "fp").exists())

    def test_flutter_tester_avoids_without_running_verify(self):
        rc, _text, err, cmds = self._run_main("flutter_tester 1234 Console 1 10,000 K")
        self.assertEqual(rc, 0)
        self.assertIn("避让", err)
        self.assertFalse(any(c and str(c[-1]).endswith("verify-done.sh") for c in cmds))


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
