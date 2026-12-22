#!/usr/bin/env python3
"""scripts/evolution_digest.py 的单元测试（纯 stdlib）。

用法：python scripts/test_evolution_digest.py
"""

import json
import os
import re
import subprocess
import sys
import tempfile
import unittest
from datetime import datetime
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import evolution_digest as ed  # noqa: E402


class DiffSnapshotTest(unittest.TestCase):
    def test_added_changed_removed(self):
        prev = {
            "rule:project:AGENTS.md": {"hash": "a", "category": "规则", "label": "项目 AGENTS.md", "path": "p", "lines": 10},
            "memory:old.md": {"hash": "x", "category": "记忆", "label": "记忆 old.md", "path": "p", "lines": 3},
            "skill:project:main-session": {"hash": "s", "category": "技能", "label": "项目技能 main-session", "path": "p", "lines": 5},
        }
        cur = {
            "rule:project:AGENTS.md": {"hash": "b", "category": "规则", "label": "项目 AGENTS.md", "path": "p", "lines": 12},
            "skill:project:main-session": {"hash": "s", "category": "技能", "label": "项目技能 main-session", "path": "p", "lines": 5},
            "agent:project:scout": {"hash": "n", "category": "子代理", "label": "项目子代理 scout", "path": "p", "lines": 7, "title": "你是 scout"},
        }
        changes = ed.diff_snapshot(prev, cur)
        by_key = {c["key"]: c for c in changes}
        self.assertEqual(set(by_key), {"rule:project:AGENTS.md", "memory:old.md", "agent:project:scout"})
        self.assertEqual(by_key["rule:project:AGENTS.md"]["kind"], "changed")
        self.assertIn("10 → 12", by_key["rule:project:AGENTS.md"]["detail"])
        self.assertEqual(by_key["memory:old.md"]["kind"], "removed")
        self.assertEqual(by_key["agent:project:scout"]["kind"], "added")
        self.assertIn("你是 scout", by_key["agent:project:scout"]["detail"])


class ClassifyCommitTest(unittest.TestCase):
    def test_categories(self):
        self.assertEqual(ed.classify_commit(["templates/agent-rules.md"])[0], "规则")
        self.assertEqual(ed.classify_commit([".claude/agents/scout.md"])[0], "子代理")
        self.assertEqual(ed.classify_commit([".claude/skills/evolution/SKILL.md"])[0], "技能")
        self.assertEqual(ed.classify_commit(["scripts/onboard.sh"])[0], "钩子")
        self.assertEqual(ed.classify_commit(["docs/decisions/alarm.md"])[0], "文档")
        self.assertEqual(ed.classify_commit(["app/lib/main.dart", "app/test/a_test.dart"])[0], "代码")
        # 混合：规则 + 代码 → 取数量多的
        primary, cats = ed.classify_commit(["AGENTS.md", "app/lib/a.dart", "app/lib/b.dart"])
        self.assertEqual(primary, "代码")
        self.assertEqual(cats["规则"], 1)
        self.assertEqual(cats["代码"], 2)


class EventsTest(unittest.TestCase):
    def test_append_dedup_sort(self):
        existing = [{"id": "b", "date": "2026-12-22", "time": "10:00", "category": "代码", "title": "b", "detail": "", "source": ""}]
        new = [
            {"id": "b", "date": "2026-12-22", "time": "10:00", "category": "代码", "title": "b2", "detail": "", "source": ""},
            {"id": "a", "date": "2026-12-23", "time": "09:00", "category": "规则", "title": "a", "detail": "", "source": ""},
        ]
        merged, added = ed.append_events(existing, new)
        self.assertEqual([e["id"] for e in added], ["a"])
        self.assertEqual([e["id"] for e in merged], ["a", "b"])

    def test_max_events_cap(self):
        with mock.patch.object(ed, "MAX_EVENTS", 2):
            existing = [{"id": f"e{i}", "date": f"2026-12-0{i+1}", "time": "", "category": "代码", "title": "", "detail": "", "source": ""} for i in range(3)]
            merged, _ = ed.append_events(existing, [])
            self.assertEqual(len(merged), 2)
            self.assertEqual(merged[0]["id"], "e2")

    def test_snapshot_events_ids_stable(self):
        changes = [{"kind": "changed", "key": "k", "category": "规则", "title": "t", "detail": "d", "source": "s"}]
        a = ed.snapshot_events(changes, now=datetime(2026, 12, 23, 9, 30))
        b = ed.snapshot_events(changes, now=datetime(2026, 12, 23, 18, 0))
        self.assertEqual(a[0]["id"], b[0]["id"])
        self.assertEqual(a[0]["time"], "09:30")


class RenderTest(unittest.TestCase):
    def test_html_escapes_and_contains_sections(self):
        events = [
            {"id": "1", "date": "2026-12-23", "time": "09:00", "category": "规则", "title": "<script>alert(1)</script>", "detail": "x & y", "source": "s"},
            {"id": "2", "date": "2026-12-22", "time": "", "category": "记忆", "title": "新增记忆", "detail": "d", "source": "s"},
        ]
        inventory = {
            "skills": [{"name": "evolution", "scope": "项目", "title": "工作流进化"}],
            "agents": [{"name": "scout", "scope": "项目", "title": "只读调研"}],
            "hooks": ["项目 hook：SessionStart"],
            "memory": {"files": 3, "index_bytes": 100},
            "rule_count": 2,
        }
        usage = {"days": 14, "sessions": 2, "skills": {"evolution": 1}, "subagents": {"scout": 2}}
        gate = {"exists": True, "ok": True, "updated": "2026-12-23 10:00", "tail": ["✅ verify-done 通过（analyze 绿）。"]}
        out = ed.render_html(events, inventory, {"shiftassistant": [" M AGENTS.md"]}, usage, gate, "2026-12-23 10:00:00", "2026-12-23")
        self.assertIn("&lt;script&gt;alert(1)&lt;/script&gt;", out)
        self.assertNotIn("<script>alert(1)</script>", out)
        self.assertIn("工作流进化看板", out)
        self.assertIn("2026-12-23", out)
        self.assertIn("2026-12-22", out)
        self.assertIn("evolution", out)
        self.assertIn("scout", out)
        self.assertIn("verify-done 通过", out)
        self.assertIn('data-cat="规则"', out)

    def _render(self, events):
        inventory = {"skills": [], "agents": [], "hooks": [], "memory": {"files": 0, "index_bytes": 0}, "rule_count": 0}
        usage = {"days": 14, "sessions": 0, "skills": {}, "subagents": {}}
        return ed.render_html(events, inventory, {}, usage, {"exists": False}, "2026-12-23 10:00:00", "2026-12-23")

    def test_data_text_includes_source(self):
        events = [{"id": "1", "date": "2026-12-23", "time": "09:00", "category": "规则",
                   "title": "更新 规则", "detail": "d", "source": "C:/Repo/Some/Path.md"}]
        out = self._render(events)
        self.assertIn('data-text="更新 规则 d c:/repo/some/path.md"', out)

    def test_zero_category_chip_disabled(self):
        events = [{"id": "1", "date": "2026-12-23", "time": "", "category": "规则",
                   "title": "t", "detail": "", "source": ""}]
        out = self._render(events)
        zero = re.search(r'<button[^>]*data-cat="记忆"[^>]*>', out)
        self.assertIsNotNone(zero)
        self.assertIn("disabled", zero.group(0))
        self.assertIn("chip zero", zero.group(0))
        self.assertIn('title="暂无事件"', zero.group(0))
        live = re.search(r'<button[^>]*data-cat="规则"[^>]*>', out)
        self.assertIsNotNone(live)
        self.assertNotIn("disabled", live.group(0))
        self.assertNotIn("zero", live.group(0))

    def test_no_match_empty_state(self):
        events = [{"id": "1", "date": "2026-12-23", "time": "", "category": "规则",
                   "title": "t", "detail": "", "source": ""}]
        out = self._render(events)
        self.assertIn('<p id="no-match" class="empty hidden">', out)
        self.assertIn("没有匹配的事件", out)
        script = out.split("<script>", 1)[1].split("</script>", 1)[0]
        self.assertIn('getElementById("no-match")', script)
        self.assertRegex(script, r'noMatch\.classList\.toggle\("hidden",\s*!\(events\.length > 0 && shown === 0\)\)')


class SaveJsonTest(unittest.TestCase):
    def test_success_no_tmp_and_valid_json(self):
        with tempfile.TemporaryDirectory() as d:
            p = Path(d) / "events.json"
            data = [{"标题": "中文", "n": 1}]
            ed.save_json(p, data)
            self.assertEqual(json.loads(p.read_text(encoding="utf-8")), data)
            self.assertEqual(sorted(x.name for x in Path(d).iterdir()), ["events.json"])

    def test_permission_error_retried(self):
        with tempfile.TemporaryDirectory() as d:
            p = Path(d) / "events.json"
            calls = {"n": 0}
            real_replace = os.replace

            def flaky(a, b):
                calls["n"] += 1
                if calls["n"] == 1:
                    raise PermissionError("locked")
                return real_replace(a, b)

            with mock.patch.object(ed.os, "replace", side_effect=flaky):
                ed.save_json(p, {"a": 1})
            self.assertEqual(calls["n"], 2)
            self.assertEqual(json.loads(p.read_text(encoding="utf-8")), {"a": 1})
            self.assertEqual([x.name for x in Path(d).iterdir()], ["events.json"])

    def test_failure_cleans_tmp(self):
        with tempfile.TemporaryDirectory() as d:
            p = Path(d) / "events.json"
            with mock.patch.object(ed.os, "replace", side_effect=PermissionError("locked")):
                with self.assertRaises(PermissionError):
                    ed.save_json(p, {"a": 1})
            self.assertEqual(list(Path(d).iterdir()), [])


class RunOrderAndGitArgsTest(unittest.TestCase):
    def test_events_written_before_snapshot_failure(self):
        with tempfile.TemporaryDirectory() as d:
            base = Path(d)
            root = base / "proj"
            root.mkdir()
            (root / "AGENTS.md").write_text("# AGENTS\nv1\n", encoding="utf-8")
            kit = base / "kit"
            kit.mkdir()
            claude = base / "claude"
            claude.mkdir()
            out = base / "out"
            out.mkdir()
            snap = out / "snapshot.json"
            snap.write_text(json.dumps({"updated": "x", "files": {}}), encoding="utf-8")
            ev = out / "events.json"
            patches = [
                mock.patch.object(ed, "OUT_DIR", out),
                mock.patch.object(ed, "SNAPSHOT_FILE", snap),
                mock.patch.object(ed, "EVENTS_FILE", ev),
                mock.patch.object(ed, "HTML_FILE", out / "index.html"),
                mock.patch.object(ed, "DIGEST_FILE", out / "digest-latest.md"),
                mock.patch.object(ed, "STOP_VERIFY_LOG", out / "none.log"),
            ]
            for p in patches:
                p.start()
                self.addCleanup(p.stop)
            real_save = ed.save_json

            def failing_snapshot(path, data):
                if Path(path) == snap:
                    raise OSError("disk full")
                return real_save(path, data)

            with mock.patch.object(ed, "save_json", side_effect=failing_snapshot):
                with self.assertRaises(OSError):
                    ed.run(now=datetime(2026, 12, 23, 9, 0), root=root, kit_dir=kit, claude_dir=claude, quiet=True)
            self.assertTrue(ev.is_file())
            stored = json.loads(ev.read_text(encoding="utf-8"))
            self.assertTrue(any(e["id"].startswith("snap:") for e in stored))

    def test_git_commits_quotepath_and_default_limit(self):
        import inspect
        default_limit = inspect.signature(ed.git_commits).parameters["limit"].default
        self.assertGreaterEqual(default_limit, 1000)
        with tempfile.TemporaryDirectory() as d:
            repo = Path(d)
            (repo / ".git").mkdir()
            captured = []

            def fake_run(args, cwd=None, timeout=30):
                captured.append(list(args))
                return 1, ""

            with mock.patch.object(ed, "run_cmd", side_effect=fake_run):
                ed.git_commits(repo, 60)
                ed.pending_changes(repo)
            self.assertEqual(captured[0][:5], ["git", "-c", "core.quotepath=false", "--no-pager", "log"])
            self.assertIn("-n1000", captured[0])
            self.assertEqual(captured[1][:3], ["git", "-c", "core.quotepath=false"])
            self.assertIn("status", captured[1])


class DigestTest(unittest.TestCase):
    def test_digest_sections(self):
        added = [{"id": "1", "date": "2026-12-23", "time": "09:00", "category": "技能", "title": "新增 项目技能 evolution", "detail": "d", "source": "s"}]
        digest = ed.build_digest(added, added, {"days": 14, "sessions": 1, "skills": {"evolution": 2}, "subagents": {}},
                                 {"exists": False}, {"shiftassistant": []}, now=datetime(2026, 12, 23, 10, 0))
        self.assertIn("本次新增事件（1 条）", digest)
        self.assertIn("新增 项目技能 evolution", digest)
        self.assertIn("今日事件（1 条）", digest)
        self.assertIn("evolution×2", digest)
        self.assertIn("工作区干净", digest)


class UsageTest(unittest.TestCase):
    def test_collect_usage_counts_skill_and_agent(self):
        with tempfile.TemporaryDirectory() as d:
            proj = Path(d) / "projects" / "slug"
            proj.mkdir(parents=True)
            lines = [
                {"message": {"content": [{"type": "tool_use", "name": "Skill", "input": {"skill": "evolution"}}]}},
                {"message": {"content": [{"type": "tool_use", "name": "Skill", "input": {"skill": "evolution"}}]}},
                {"message": {"content": [{"type": "tool_use", "name": "Agent", "input": {"subagent_type": "scout"}}]}},
                {"message": {"content": [{"type": "text", "text": "hi"}]}},
            ]
            (proj / "s1.jsonl").write_text("\n".join(json.dumps(x) for x in lines) + "\nnot-json\n", encoding="utf-8")
            usage = ed.collect_usage("slug", days=14, claude_dir=Path(d))
            self.assertEqual(usage["sessions"], 1)
            self.assertEqual(usage["skills"], {"evolution": 2})
            self.assertEqual(usage["subagents"], {"scout": 1})


class GateTest(unittest.TestCase):
    def test_gate_status_pass_and_missing(self):
        with tempfile.TemporaryDirectory() as d:
            self.assertFalse(ed.gate_status(Path(d) / "none.log")["exists"])
            log = Path(d) / "stop-verify.log"
            log.write_text("Analyzing app...\nNo issues found!\n✅ verify-done 通过（analyze 绿）。\n", encoding="utf-8")
            g = ed.gate_status(log)
            self.assertTrue(g["exists"])
            self.assertTrue(g["ok"])
            log.write_text("❌ flutter analyze 没通过。\n", encoding="utf-8")
            self.assertFalse(ed.gate_status(log)["ok"])


class EndToEndTest(unittest.TestCase):
    def test_run_baseline_then_change(self):
        with tempfile.TemporaryDirectory() as d:
            base = Path(d)
            root = base / "proj"
            kit = base / "kit"
            claude = base / "claude"
            (root / ".claude" / "agents").mkdir(parents=True)
            (root / "app").mkdir()
            (root / "AGENTS.md").write_text("# AGENTS\nv1\n", encoding="utf-8")
            (root / "app" / "pubspec.yaml").write_text("name: x\nversion: 1.0.0+1\n", encoding="utf-8")
            (root / ".claude" / "agents" / "scout.md").write_text("---\nname: scout\n---\n# scout\n", encoding="utf-8")
            kit.mkdir()
            claude.mkdir()
            # 初始化 git 仓库并提交一次，验证 git 事件入库
            for args in (
                ["git", "init", "-q"],
                ["git", "config", "user.email", "t@example.com"],
                ["git", "config", "user.name", "t"],
                ["git", "add", "."],
                ["git", "commit", "-q", "-m", "init: 建仓库"],
            ):
                subprocess.run(args, cwd=str(root), check=True, capture_output=True)
            out = base / "out"
            patches = [
                mock.patch.object(ed, "OUT_DIR", out),
                mock.patch.object(ed, "SNAPSHOT_FILE", out / "snapshot.json"),
                mock.patch.object(ed, "EVENTS_FILE", out / "events.json"),
                mock.patch.object(ed, "HTML_FILE", out / "index.html"),
                mock.patch.object(ed, "DIGEST_FILE", out / "digest-latest.md"),
                mock.patch.object(ed, "STOP_VERIFY_LOG", out / "none.log"),
            ]
            for p in patches:
                p.start()
                self.addCleanup(p.stop)
            now1 = datetime(2026, 12, 23, 9, 0)
            r1 = ed.run(now=now1, root=root, kit_dir=kit, claude_dir=claude, quiet=True)
            # 第一次：基线，不产生快照 diff 事件；但 git 历史里有一条提交
            self.assertFalse(any(e["id"].startswith("snap:") for e in r1["added"]))
            self.assertTrue(any("建仓库" in e["title"] for e in r1["added"]))
            self.assertTrue((out / "index.html").is_file())
            # 改 AGENTS.md + 新增一个子代理
            (root / "AGENTS.md").write_text("# AGENTS\nv2\n", encoding="utf-8")
            (root / ".claude" / "agents" / "verifier.md").write_text("---\nname: verifier\n---\n# verifier\n", encoding="utf-8")
            now2 = datetime(2026, 12, 23, 10, 0)
            r2 = ed.run(now=now2, root=root, kit_dir=kit, claude_dir=claude, quiet=True)
            snap = [e for e in r2["added"] if e["id"].startswith("snap:")]
            titles = {e["title"] for e in snap}
            self.assertIn("更新 项目 AGENTS.md", titles)
            self.assertIn("新增 项目子代理 verifier", titles)
            self.assertEqual(len(r2["added"]), len(snap))  # git 提交已去重，不再重复入库
            html_text = (out / "index.html").read_text(encoding="utf-8")
            self.assertIn("更新 项目 AGENTS.md", html_text)
            self.assertIn("verifier", html_text)
            # 第三次无变化 → 无新增
            r3 = ed.run(now=datetime(2026, 12, 23, 11, 0), root=root, kit_dir=kit, claude_dir=claude, quiet=True)
            self.assertEqual(r3["added"], [])


if __name__ == "__main__":
    unittest.main(verbosity=1)
