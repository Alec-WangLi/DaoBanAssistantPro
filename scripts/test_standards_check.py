#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""scripts/standards_check.py 的测试（纯 stdlib）。

用法：python scripts/test_standards_check.py

钉两件事：
1. 当前仓库的规范层自检是绿的；
2. 规范文档引用一个「本地盘上有、但被 .gitignore 排除」的路径（tools/ 这类）时，
   检查必须报红 —— 全新 clone 上没有这些文件，不能靠本机碰巧存在蒙混过关。
"""
from __future__ import annotations

import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCRIPT = ROOT / "scripts" / "standards_check.py"


class StandardsCheckTests(unittest.TestCase):
    def test_current_repo_passes(self):
        r = subprocess.run(
            [sys.executable, str(SCRIPT)],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
        )
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertIn("路径全部存在，矩阵与条目一一对应。", r.stdout)

    def test_gitignored_path_reference_is_rejected(self):
        tmp = Path(tempfile.mkdtemp(prefix="standards-check-test-"))
        self.addCleanup(shutil.rmtree, tmp, True)
        (tmp / "scripts").mkdir()
        shutil.copy2(SCRIPT, tmp / "scripts" / "standards_check.py")
        shutil.copy2(ROOT / ".gitignore", tmp / ".gitignore")
        std = tmp / "docs" / "standards"
        std.mkdir(parents=True)
        for name in ("README.md", "design-principles.md", "ui-standards.md"):
            (std / name).write_text("# x\n", encoding="utf-8")
        (std / "dev-standards.md").write_text(
            "# dev\n\n### E1. 示例\n- 本地脚本 `tools/flutter-test.sh`\n",
            encoding="utf-8",
        )
        # 本地盘上真有这个文件（模拟本机 tools/），但它被 .gitignore 排除
        (tmp / "tools").mkdir()
        (tmp / "tools" / "flutter-test.sh").write_text("#!/usr/bin/env bash\n", encoding="utf-8")
        subprocess.run(["git", "init", "-q"], cwd=tmp, check=True)
        r = subprocess.run(
            [sys.executable, str(tmp / "scripts" / "standards_check.py")],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
        )
        self.assertEqual(r.returncode, 1, r.stdout)
        self.assertIn("tools/flutter-test.sh", r.stdout)
        self.assertIn("gitignore", r.stdout)


if __name__ == "__main__":
    unittest.main(verbosity=2)
