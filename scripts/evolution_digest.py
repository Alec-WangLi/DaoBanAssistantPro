#!/usr/bin/env python3
"""工作流进化看板：把「规则 / 技能 / 子代理 / 钩子 / 记忆 / 文档 / 门禁」的变化
汇总成时间线 + 本地静态 HTML（双击就能看，不需要常驻服务）。

用法：
  python scripts/evolution_digest.py            # 扫描、追加事件、写 HTML 与 digest
  python scripts/evolution_digest.py --open     # 写完顺手用默认浏览器打开
  python scripts/evolution_digest.py --days 90  # git 历史回看天数（默认 60）

产物（都在 work/evolution/，work/ 已 gitignore）：
  index.html       自包含静态看板（内联 CSS/JS，无外部请求）
  events.json      事件库（每次运行只追加、按 id 去重）
  snapshot.json    上次扫描的文件指纹（用来算「这次变了什么」）
  digest-latest.md 本次摘要（可直接贴给主会话 / 当每日简报）

数据来源（全部只读）：
  1. 文件快照 diff：全局 CLAUDE.md / settings.json / skills / agents、kit 规则模板、
     项目 AGENTS.md / .claude/settings.json / skills / agents / scripts / docs、
     Claude auto-memory 的 memory/*.md；
  2. 两个仓库（shiftassistant、windows-agent-kit）的 git 提交史，按改动文件归类；
  3. ~/.claude/projects/<slug>/*.jsonl 近 N 天的 Skill / Agent 调用次数；
  4. work/tmp/stop-verify.log 最近一次 Stop 门禁结果。
不修改任何被观察的文件；只写 work/evolution/ 与 work/tmp/。
"""

import argparse
import hashlib
import html
import json
import os
import re
import subprocess
import sys
import tempfile
import time
from collections import Counter
from datetime import datetime, timedelta
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "work" / "evolution"
SNAPSHOT_FILE = OUT_DIR / "snapshot.json"
EVENTS_FILE = OUT_DIR / "events.json"
HTML_FILE = OUT_DIR / "index.html"
DIGEST_FILE = OUT_DIR / "digest-latest.md"

HOME = Path.home()
CLAUDE_DIR = HOME / ".claude"
KIT_DIR = Path(os.environ.get("WINDOWS_AGENT_KIT", "")) if os.environ.get("WINDOWS_AGENT_KIT") else (
    HOME / "Documents" / "Claude Data" / "各种工具部署" / "windows-agent-kit"
)
STOP_VERIFY_LOG = ROOT / "work" / "tmp" / "stop-verify.log"

CATEGORIES = ["规则", "技能", "子代理", "钩子", "记忆", "文档", "版本", "门禁", "代码"]
MAX_EVENTS = 5000
USAGE_MAX_FILES = 300
USAGE_MAX_BYTES = 120 * 1024 * 1024


# --------------------------------------------------------------------------
# 基础工具
# --------------------------------------------------------------------------

def project_slug(root=None) -> str:
    """Claude auto-memory 的目录名：绝对路径里每个非字母数字字符换成 '-'。"""
    root = ROOT if root is None else root
    return re.sub(r"[^A-Za-z0-9]", "-", str(root))


def memory_dir(root=None) -> Path:
    return CLAUDE_DIR / "projects" / project_slug(root) / "memory"


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 16), b""):
            h.update(chunk)
    return h.hexdigest()


def read_text(path: Path, limit: int = 200000) -> str:
    try:
        with open(path, "r", encoding="utf-8", errors="replace") as f:
            return f.read(limit)
    except Exception:
        return ""


def run_cmd(args, cwd=None, timeout=30):
    try:
        proc = subprocess.run(
            args,
            cwd=str(cwd) if cwd else None,
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=timeout,
        )
        return proc.returncode, proc.stdout or ""
    except Exception:
        return 1, ""


def first_heading(path: Path, fallback: str) -> str:
    """取文件第一个像样的标题：跳过 YAML frontmatter 的 --- 分隔线。"""
    lines = read_text(path, 4000).splitlines()
    start = 0
    description = ""
    if lines and lines[0].strip() == "---":
        for j in range(1, len(lines)):
            if lines[j].strip() == "---":
                start = j + 1
                break
            m = re.match(r"^description:\s*(.+)$", lines[j].strip())
            if m:
                description = m.group(1).strip().strip("'\"")[:80]
    first_line = ""
    for line in lines[start:]:
        s = line.strip()
        if not s or s == "---":
            continue
        if s.startswith("#"):
            return s.lstrip("#").strip()[:80]
        if not first_line:
            first_line = s[:80]
    return description or first_line or fallback


def line_count(path: Path) -> int:
    try:
        with open(path, "r", encoding="utf-8", errors="replace") as f:
            return sum(1 for _ in f)
    except Exception:
        return 0


# --------------------------------------------------------------------------
# 1) 被观察文件清单
# --------------------------------------------------------------------------

def collect_files(root=None, kit_dir=None, claude_dir=None) -> dict:
    """返回 {key: {hash, category, label, path, lines, title}}。缺的文件自动跳过。"""
    root = ROOT if root is None else root
    kit_dir = KIT_DIR if kit_dir is None else kit_dir
    claude_dir = CLAUDE_DIR if claude_dir is None else claude_dir
    out = {}

    def add(key, path, category, label, title=None, with_title=False):
        p = Path(path)
        if not p.is_file():
            return
        meta = {
            "hash": sha256_file(p),
            "category": category,
            "label": label,
            "path": str(p),
            "lines": line_count(p),
        }
        if with_title:
            meta["title"] = first_heading(p, label)
        out[key] = meta

    # 规则
    add("rule:project:AGENTS.md", root / "AGENTS.md", "规则", "项目 AGENTS.md")
    add("rule:global:CLAUDE.md", claude_dir / "CLAUDE.md", "规则", "全局 CLAUDE.md")
    add("rule:kit:template", kit_dir / "templates" / "agent-rules.md", "规则", "kit 规则模板 agent-rules.md")
    add("rule:kit:AGENTS.md", kit_dir / "AGENTS.md", "规则", "kit 部署说明 AGENTS.md")

    # 钩子 / 门禁脚本
    add("hook:project:settings.json", root / ".claude" / "settings.json", "钩子", "项目 hooks（.claude/settings.json）")
    add("hook:global:settings.json", claude_dir / "settings.json", "钩子", "全局 hooks（~/.claude/settings.json）")
    for name in (
        "onboard.sh",
        "pretooluse-gate.sh",
        "pretooluse_gate.py",
        "verify-done.sh",
        "stop-verify.sh",
        "stop_verify.py",
        "consolidate-memory.sh",
    ):
        add(f"hook:project:scripts/{name}", root / "scripts" / name, "钩子", f"脚本 scripts/{name}")
    for name in ("auto-sync.ps1", "verify-skills.py", "verify.ps1", "install-agent-rules.ps1"):
        add(f"hook:kit:setup/{name}", kit_dir / "setup" / name, "钩子", f"kit 脚本 setup/{name}")

    # 技能
    for base, scope, scope_label in (
        (root / ".claude" / "skills", "project", "项目"),
        (claude_dir / "skills", "global", "用户级"),
    ):
        if base.is_dir():
            for d in sorted(base.iterdir()):
                skill_md = d / "SKILL.md"
                if skill_md.is_file():
                    add(
                        f"skill:{scope}:{d.name}",
                        skill_md,
                        "技能",
                        f"{scope_label}技能 {d.name}",
                        with_title=True,
                    )

    # 子代理
    for base, scope, scope_label in (
        (root / ".claude" / "agents", "project", "项目"),
        (claude_dir / "agents", "global", "用户级"),
    ):
        if base.is_dir():
            for md in sorted(base.glob("*.md")):
                add(
                    f"agent:{scope}:{md.stem}",
                    md,
                    "子代理",
                    f"{scope_label}子代理 {md.stem}",
                    with_title=True,
                )

    # 记忆
    mdir = memory_dir(root)
    if mdir.is_dir():
        for md in sorted(mdir.glob("*.md")):
            add(f"memory:{md.name}", md, "记忆", f"记忆 {md.name}", with_title=True)

    # 文档（决策 / 规范 / 更新日志）
    for sub, label in (("docs/decisions", "决策"), ("docs/standards", "规范"), ("docs/changelog", "更新日志")):
        d = root / sub
        if d.is_dir():
            for md in sorted(d.glob("*.md")):
                add(f"doc:{sub}/{md.name}", md, "文档", f"{label} {md.name}")

    # 版本
    pubspec = root / "app" / "pubspec.yaml"
    if pubspec.is_file():
        m = re.search(r"^version:\s*(\S+)", read_text(pubspec), re.M)
        meta = {
            "hash": hashlib.sha256((m.group(1) if m else "unknown").encode()).hexdigest(),
            "category": "版本",
            "label": "App 版本（pubspec version）",
            "path": str(pubspec),
            "lines": 1,
            "title": m.group(1) if m else "unknown",
        }
        out["version:pubspec"] = meta

    return out


def diff_snapshot(prev_files: dict, cur_files: dict) -> list:
    """对比两次快照，返回变更列表（不含事件 id/日期，由调用方补）。"""
    changes = []
    prev_keys = set(prev_files)
    cur_keys = set(cur_files)
    for key in sorted(cur_keys - prev_keys):
        m = cur_files[key]
        changes.append({
            "kind": "added",
            "key": key,
            "category": m["category"],
            "title": f"新增 {m['label']}",
            "detail": _meta_detail(m, "新文件"),
            "source": m["path"],
        })
    for key in sorted(prev_keys - cur_keys):
        m = prev_files[key]
        changes.append({
            "kind": "removed",
            "key": key,
            "category": m["category"],
            "title": f"移除 {m['label']}",
            "detail": "文件已不存在",
            "source": m["path"],
        })
    for key in sorted(prev_keys & cur_keys):
        a, b = prev_files[key], cur_files[key]
        if a.get("hash") != b.get("hash"):
            changes.append({
                "kind": "changed",
                "key": key,
                "category": b["category"],
                "title": f"更新 {b['label']}",
                "detail": _meta_detail(b, f"行数 {a.get('lines', '?')} → {b.get('lines', '?')}"),
                "source": b["path"],
            })
    return changes


def _meta_detail(meta: dict, fallback: str) -> str:
    title = meta.get("title")
    if title and title != meta.get("label"):
        return f"{title}（{fallback}）"
    return fallback


# --------------------------------------------------------------------------
# 2) Git 提交史
# --------------------------------------------------------------------------

def classify_commit(files: list) -> tuple:
    """按改动文件给一个主分类 + 摘要细节。"""
    cats = Counter()
    for f in files:
        fl = f.replace("\\", "/")
        if fl in ("AGENTS.md", "CLAUDE.md") or fl.startswith("templates/") or "agent-rules" in fl:
            cats["规则"] += 1
        elif fl.startswith(".claude/agents/"):
            cats["子代理"] += 1
        elif fl.startswith(".claude/skills/"):
            cats["技能"] += 1
        elif fl.startswith("scripts/") or fl == ".claude/settings.json" or fl.startswith("setup/"):
            cats["钩子"] += 1
        elif fl.startswith("docs/"):
            cats["文档"] += 1
        elif fl in ("README.md", "PRODUCT_SPEC.md", "BUILD.md") or fl.startswith("site/") or fl.endswith(".md"):
            cats["文档"] += 1
        else:
            cats["代码"] += 1
    priority = ["规则", "钩子", "技能", "子代理", "文档", "代码"]
    primary = next((c for c in priority if cats.get(c)), "代码")
    if len(files) > 0 and len(cats) > 1:
        primary = max(cats.items(), key=lambda kv: (kv[1], -priority.index(kv[0])))[0]
    return primary, cats


def git_commits(repo: Path, days: int, limit: int = 1000) -> list:
    """返回 [{hash, date, subject, files}]，按时间倒序。"""
    if not (repo / ".git").exists():
        return []
    rc, out = run_cmd(
        [
            "git", "-c", "core.quotepath=false", "--no-pager", "log",
            f"-n{limit}",
            f"--since={days} days ago",
            "--date=short",
            "--pretty=format:@@%H%x1f%ad%x1f%s",
            "--name-only",
        ],
        cwd=repo,
        timeout=30,
    )
    if rc != 0:
        return []
    commits = []
    cur = None
    for line in out.splitlines():
        if line.startswith("@@"):
            parts = line[2:].split("\x1f")
            if len(parts) >= 3:
                cur = {"hash": parts[0], "date": parts[1], "subject": parts[2], "files": []}
                commits.append(cur)
        elif line.strip() and cur is not None:
            cur["files"].append(line.strip())
    return commits


def commit_events(repo_name: str, repo: Path, days: int) -> list:
    events = []
    for c in git_commits(repo, days):
        cat, cats = classify_commit(c["files"])
        summary = "、".join(f"{k}×{v}" for k, v in cats.most_common())
        names = "、".join(Path(f).name for f in c["files"][:4])
        if len(c["files"]) > 4:
            names += f" 等 {len(c['files'])} 个文件"
        events.append({
            "id": f"git:{repo_name}:{c['hash']}",
            "date": c["date"],
            "time": "",
            "category": cat,
            "title": c["subject"][:120],
            "detail": f"{repo_name} · {c['hash'][:7]} · {summary} · {names}",
            "source": f"{repo_name}:{c['hash'][:7]}",
        })
    return events


def pending_changes(repo: Path, limit: int = 25) -> list:
    rc, out = run_cmd(["git", "-c", "core.quotepath=false", "--no-pager", "status", "--short"], cwd=repo)
    if rc != 0:
        return []
    lines = [l for l in out.splitlines() if l.strip()]
    return lines[:limit] + ([f"… 另有 {len(lines) - limit} 行"] if len(lines) > limit else [])


# --------------------------------------------------------------------------
# 3) 使用统计（近 N 天会话 jsonl）
# --------------------------------------------------------------------------

def collect_usage(slug: str, days: int = 14, claude_dir=None) -> dict:
    claude_dir = CLAUDE_DIR if claude_dir is None else claude_dir
    proj = claude_dir / "projects" / slug
    result = {
        "days": days,
        "sessions": 0,
        "skills": {},
        "subagents": {},
        "scanned_files": 0,
        "truncated": False,
    }
    if not proj.is_dir():
        return result
    cutoff = time.time() - days * 86400
    files = []
    for fp in proj.glob("*.jsonl"):
        try:
            st = fp.stat()
        except Exception:
            continue
        if st.st_mtime >= cutoff:
            files.append((st.st_mtime, st.st_size, fp))
    files.sort(reverse=True)
    skills, agents = Counter(), Counter()
    bytes_read = 0
    for _, size, fp in files[:USAGE_MAX_FILES]:
        if bytes_read + size > USAGE_MAX_BYTES:
            result["truncated"] = True
            break
        bytes_read += size
        result["sessions"] += 1
        result["scanned_files"] += 1
        try:
            with open(fp, "r", encoding="utf-8", errors="replace") as f:
                for line in f:
                    if '"tool_use"' not in line:
                        continue
                    try:
                        obj = json.loads(line)
                    except Exception:
                        continue
                    msg = obj.get("message") if isinstance(obj, dict) else None
                    content = msg.get("content") if isinstance(msg, dict) else None
                    if not isinstance(content, list):
                        continue
                    for item in content:
                        if not isinstance(item, dict) or item.get("type") != "tool_use":
                            continue
                        name = item.get("name") or ""
                        inp = item.get("input") or {}
                        if name == "Skill":
                            label = inp.get("skill") or inp.get("command") or "?"
                            skills[str(label)] += 1
                        elif name in ("Agent", "Task"):
                            label = inp.get("subagent_type") or "general"
                            agents[str(label)] += 1
                        elif name == "Workflow":
                            agents["workflow"] += 1
                        elif name == "mcp__ccd_session__start_session":
                            agents["start_session"] += 1
        except Exception:
            continue
    result["skills"] = dict(skills.most_common())
    result["subagents"] = dict(agents.most_common())
    return result


# --------------------------------------------------------------------------
# 4) 门禁状态
# --------------------------------------------------------------------------

def gate_status(log_path=None) -> dict:
    p = Path(STOP_VERIFY_LOG if log_path is None else log_path)
    if not p.is_file():
        return {"exists": False}
    text = read_text(p, 100000)
    ok = "verify-done 通过" in text
    tail = [l for l in text.splitlines() if l.strip()][-3:]
    mtime = datetime.fromtimestamp(p.stat().st_mtime).strftime("%Y-%m-%d %H:%M")
    return {"exists": True, "ok": ok, "updated": mtime, "tail": tail}


# --------------------------------------------------------------------------
# 事件库
# --------------------------------------------------------------------------

def load_events(path=None) -> list:
    try:
        data = json.loads(Path(EVENTS_FILE if path is None else path).read_text(encoding="utf-8"))
        return data if isinstance(data, list) else []
    except Exception:
        return []


def append_events(existing: list, new_events: list) -> tuple:
    """按 id 去重追加；返回 (合并后的列表, 实际新增的事件)。"""
    seen = {e.get("id") for e in existing if isinstance(e, dict)}
    added = []
    for e in new_events:
        if not e.get("id") or e["id"] in seen:
            continue
        seen.add(e["id"])
        existing.append(e)
        added.append(e)
    existing.sort(key=lambda e: (e.get("date", ""), e.get("time", ""), e.get("id", "")), reverse=True)
    if len(existing) > MAX_EVENTS:
        existing = existing[:MAX_EVENTS]
    return existing, added


def now_parts(now=None):
    now = now or datetime.now()
    return now.strftime("%Y-%m-%d"), now.strftime("%H:%M")


def snapshot_events(changes: list, now=None) -> list:
    date, tm = now_parts(now)
    events = []
    for c in changes:
        digest = hashlib.sha1(f"{date}|{c['kind']}|{c['key']}|{c.get('detail', '')}".encode("utf-8")).hexdigest()[:10]
        events.append({
            "id": f"snap:{date}:{c['kind']}:{c['key']}:{digest}",
            "date": date,
            "time": tm,
            "category": c["category"],
            "title": c["title"],
            "detail": c["detail"],
            "source": c["source"],
        })
    return events


def save_json(path: Path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(dir=str(path.parent), prefix=path.name + ".", suffix=".tmp")
    tmp = Path(tmp_name)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(json.dumps(data, ensure_ascii=False, indent=1))
        for attempt in range(3):
            try:
                os.replace(str(tmp), str(path))
                break
            except PermissionError:
                if attempt == 2:
                    raise
                time.sleep(0.1)
    except BaseException:
        try:
            tmp.unlink()
        except OSError:
            pass
        raise


# --------------------------------------------------------------------------
# HTML 渲染
# --------------------------------------------------------------------------

CAT_COLORS = {
    "规则": "#6d5dfc",
    "技能": "#0e9f6e",
    "子代理": "#d97706",
    "钩子": "#2563eb",
    "记忆": "#db2777",
    "文档": "#0891b2",
    "版本": "#7c3aed",
    "门禁": "#dc2626",
    "代码": "#64748b",
}


def esc(s) -> str:
    return html.escape(str(s if s is not None else ""), quote=True)


def render_html(events: list, inventory: dict, pending: dict, usage: dict, gate: dict, generated: str, today: str) -> str:
    today_events = [e for e in events if e.get("date") == today]
    # 按日期分组
    groups = []
    by_date = {}
    for e in events:
        d = e.get("date") or "未知日期"
        if d not in by_date:
            by_date[d] = []
            groups.append(d)
        by_date[d].append(e)

    def badge(cat):
        color = CAT_COLORS.get(cat, "#64748b")
        return f'<span class="badge" style="--c:{color}">{esc(cat)}</span>'

    timeline_html = []
    for d in groups:
        items = []
        for e in by_date[d]:
            cat = e.get("category", "代码")
            items.append(
                f'<div class="event" data-cat="{esc(cat)}" data-text="{esc((e.get("title","") + " " + e.get("detail","") + " " + e.get("source","")).lower())}">'
                f'<div class="dot" style="--c:{CAT_COLORS.get(cat, "#64748b")}"></div>'
                f'<div class="ev-body">{badge(cat)}'
                f'<span class="ev-title">{esc(e.get("title", ""))}</span>'
                f'<div class="ev-detail">{esc(e.get("detail", ""))}</div>'
                f'<div class="ev-meta">{esc(e.get("time", ""))} {esc(e.get("source", ""))}</div>'
                f"</div></div>"
            )
        timeline_html.append(
            f'<section class="day"><h2>{esc(d)}<span class="count">{len(by_date[d])} 条</span></h2>'
            + "".join(items) + "</section>"
        )
    if not timeline_html:
        timeline_html.append('<p class="empty">还没有事件。先让看板跑一次（建立基线），之后每次运行都会记录变化。</p>')

    def list_panel(title, items, empty="（无）"):
        rows = "".join(items) if items else f'<li class="muted">{esc(empty)}</li>'
        return f'<div class="panel"><h3>{esc(title)}</h3><ul>{rows}</ul></div>'

    inv = inventory
    skill_items = [
        f'<li><b>{esc(s["name"])}</b> <span class="tag">{esc(s["scope"])}</span><span class="muted">{esc(s.get("title", ""))}</span></li>'
        for s in inv.get("skills", [])
    ]
    agent_items = [
        f'<li><b>{esc(a["name"])}</b> <span class="tag">{esc(a["scope"])}</span><span class="muted">{esc(a.get("title", ""))}</span></li>'
        for a in inv.get("agents", [])
    ]
    hook_items = [f"<li>{esc(h)}</li>" for h in inv.get("hooks", [])]
    pending_items = []
    for repo_name, lines in pending.items():
        if lines:
            pending_items.append(f'<li class="repo-head">{esc(repo_name)}：{len(lines)} 行未提交</li>')
            pending_items += [f'<li class="mono">{esc(l)}</li>' for l in lines]
    if not pending_items:
        pending_items = []

    usage_items = []
    if usage.get("skills"):
        usage_items.append('<li class="repo-head">技能调用（近 %d 天）</li>' % usage.get("days", 14))
        usage_items += [f'<li>{esc(k)} <span class="tag">{v}</span></li>' for k, v in usage["skills"].items()]
    if usage.get("subagents"):
        usage_items.append('<li class="repo-head">子代理 / 编排调用（近 %d 天）</li>' % usage.get("days", 14))
        usage_items += [f'<li>{esc(k)} <span class="tag">{v}</span></li>' for k, v in usage["subagents"].items()]
    if not usage_items:
        usage_items = ['<li class="muted">（近 %d 天没有扫到 Skill / Agent 调用）</li>' % usage.get("days", 14)]

    gate_items = []
    if gate.get("exists"):
        cls = "ok" if gate.get("ok") else "fail"
        gate_items.append(
            f'<li><span class="tag {cls}">{"通过" if gate.get("ok") else "未通过 / 无结论"}</span>'
            f'<span class="muted">{esc(gate.get("updated", ""))}</span></li>'
        )
        gate_items += [f'<li class="mono">{esc(t)}</li>' for t in gate.get("tail", [])]
    else:
        gate_items = ['<li class="muted">还没有 work/tmp/stop-verify.log（Stop 门禁没跑过）</li>']

    memory = inv.get("memory", {})
    stats = [
        ("今日变化", len(today_events)),
        ("事件总数", len(events)),
        ("规则文件", inv.get("rule_count", 0)),
        ("技能", len(inv.get("skills", []))),
        ("子代理", len(inv.get("agents", []))),
        ("记忆文件", memory.get("files", 0)),
        ("近 %d 天会话" % usage.get("days", 14), usage.get("sessions", 0)),
    ]
    stat_html = "".join(
        f'<div class="stat"><div class="stat-num">{esc(n)}</div><div class="stat-label">{esc(l)}</div></div>'
        for l, n in stats
    )
    cat_counts = Counter(e.get("category", "") for e in events)
    chips = "".join(
        (
            f'<button class="chip zero" data-cat="{esc(c)}" style="--c:{CAT_COLORS.get(c, "#64748b")}" disabled title="暂无事件">{esc(c)}</button>'
            if not cat_counts.get(c)
            else f'<button class="chip" data-cat="{esc(c)}" style="--c:{CAT_COLORS.get(c, "#64748b")}">{esc(c)}</button>'
        )
        for c in CATEGORIES
    )

    return f"""<!DOCTYPE html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>工作流进化看板 · 倒班助手Pro</title>
<style>
:root {{ --bg:#f6f7fb; --card:#fff; --ink:#1e2433; --muted:#6b7280; --line:#e5e7eb; --accent:#6d5dfc; }}
* {{ box-sizing:border-box; }}
body {{ margin:0; background:var(--bg); color:var(--ink); font:14px/1.6 -apple-system,"Segoe UI","Microsoft YaHei",sans-serif; }}
header {{ padding:28px 24px 18px; max-width:1160px; margin:0 auto; }}
h1 {{ margin:0 0 4px; font-size:24px; }}
.sub {{ color:var(--muted); font-size:13px; }}
.stats {{ display:flex; flex-wrap:wrap; gap:10px; margin-top:16px; }}
.stat {{ background:var(--card); border:1px solid var(--line); border-radius:12px; padding:10px 16px; min-width:92px; }}
.stat-num {{ font-size:20px; font-weight:700; color:var(--accent); }}
.stat-label {{ font-size:12px; color:var(--muted); }}
main {{ max-width:1160px; margin:0 auto; padding:0 24px 48px; display:grid; grid-template-columns:minmax(0,1fr) 340px; gap:20px; }}
@media (max-width:900px) {{ main {{ grid-template-columns:1fr; }} }}
.toolbar {{ display:flex; flex-wrap:wrap; gap:8px; align-items:center; margin-bottom:14px; }}
.chip {{ border:1px solid var(--line); background:var(--card); border-radius:999px; padding:4px 12px; cursor:pointer; font:inherit; }}
.chip.active {{ background:var(--c); color:#fff; border-color:var(--c); }}
.chip.zero {{ opacity:.45; cursor:not-allowed; }}
#search {{ flex:1; min-width:160px; padding:6px 12px; border:1px solid var(--line); border-radius:999px; font:inherit; }}
.day {{ margin-bottom:22px; }}
.day h2 {{ font-size:15px; margin:0 0 8px; display:flex; gap:8px; align-items:baseline; }}
.count {{ font-weight:400; color:var(--muted); font-size:12px; }}
.event {{ display:flex; gap:10px; background:var(--card); border:1px solid var(--line); border-radius:10px; padding:10px 12px; margin-bottom:8px; }}
.dot {{ width:8px; height:8px; border-radius:50%; background:var(--c); margin-top:7px; flex:none; }}
.ev-body {{ min-width:0; }}
.ev-title {{ font-weight:600; margin-left:6px; }}
.ev-detail {{ color:#374151; word-break:break-word; }}
.ev-meta {{ color:var(--muted); font-size:12px; word-break:break-all; }}
.badge {{ display:inline-block; font-size:12px; padding:0 7px; border-radius:6px; color:#fff; background:var(--c); }}
.tag {{ display:inline-block; font-size:12px; padding:0 6px; border-radius:6px; background:#eef0f7; margin-left:6px; }}
.tag.ok {{ background:#dcfce7; color:#166534; }}
.tag.fail {{ background:#fee2e2; color:#991b1b; }}
.panel {{ background:var(--card); border:1px solid var(--line); border-radius:12px; padding:12px 14px; margin-bottom:14px; }}
.panel h3 {{ margin:0 0 8px; font-size:14px; }}
.panel ul {{ margin:0; padding:0; list-style:none; }}
.panel li {{ padding:3px 0; border-bottom:1px dashed var(--line); word-break:break-word; }}
.panel li:last-child {{ border-bottom:none; }}
.muted {{ color:var(--muted); }}
.mono {{ font-family:Consolas,monospace; font-size:12px; white-space:pre-wrap; }}
.repo-head {{ font-weight:600; color:#374151; }}
.empty {{ color:var(--muted); }}
.hidden {{ display:none; }}
</style>
</head>
<body>
<header>
  <h1>工作流进化看板</h1>
  <div class="sub">倒班助手Pro · 生成于 {esc(generated)} · 数据源：文件快照 diff / git 提交史 / 会话调用统计 / 门禁日志</div>
  <div class="stats">{stat_html}</div>
</header>
<main>
  <div>
    <div class="toolbar">
      <button class="chip active" data-cat="">全部</button>
      {chips}
      <input id="search" placeholder="搜索事件（标题 / 详情 / 文件名）…">
    </div>
    <div id="timeline">
      {''.join(timeline_html)}
      <p id="no-match" class="empty hidden">没有匹配的事件，换个关键词或点「全部」。</p>
    </div>
  </div>
  <aside>
    {list_panel("技能清单", skill_items)}
    {list_panel("子代理清单", agent_items)}
    {list_panel("钩子与脚本", hook_items)}
    {list_panel("记忆索引", [f'<li>MEMORY.md <span class="tag">{esc(memory.get("index_bytes", 0))} 字节</span></li>', f'<li>记忆文件 <span class="tag">{esc(memory.get("files", 0))} 个</span></li>'], "无 auto-memory")}
    {list_panel("使用统计", usage_items)}
    {list_panel("最近门禁（Stop verify）", gate_items)}
    {list_panel("当前未提交", pending_items, "工作区干净")}
  </aside>
</main>
<script>
(function () {{
  var activeCat = "";
  var chips = document.querySelectorAll(".chip");
  var events = Array.prototype.slice.call(document.querySelectorAll(".event"));
  var search = document.getElementById("search");
  function apply() {{
    var q = (search.value || "").trim().toLowerCase();
    var shown = 0;
    events.forEach(function (el) {{
      var okCat = !activeCat || el.getAttribute("data-cat") === activeCat;
      var okQ = !q || (el.getAttribute("data-text") || "").indexOf(q) >= 0;
      var visible = okCat && okQ;
      el.classList.toggle("hidden", !visible);
      if (visible) {{ shown += 1; }}
    }});
    document.querySelectorAll(".day").forEach(function (day) {{
      var any = day.querySelector(".event:not(.hidden)");
      day.classList.toggle("hidden", !any);
    }});
    var noMatch = document.getElementById("no-match");
    if (noMatch) {{
      noMatch.classList.toggle("hidden", !(events.length > 0 && shown === 0));
    }}
  }}
  chips.forEach(function (chip) {{
    chip.addEventListener("click", function () {{
      if (chip.disabled) {{ return; }}
      chips.forEach(function (c) {{ c.classList.remove("active"); }});
      chip.classList.add("active");
      activeCat = chip.getAttribute("data-cat") || "";
      apply();
    }});
  }});
  search.addEventListener("input", apply);
}})();
</script>
</body>
</html>
"""


def build_inventory(files: dict, root=None, claude_dir=None) -> dict:
    root = ROOT if root is None else root
    claude_dir = CLAUDE_DIR if claude_dir is None else claude_dir
    skills, agents, hooks = [], [], []
    for key, m in sorted(files.items()):
        if m["category"] == "技能":
            parts = key.split(":", 2)
            skills.append({
                "name": parts[2] if len(parts) > 2 else m["label"],
                "scope": "项目" if len(parts) > 1 and parts[1] == "project" else "用户级",
                "title": m.get("title", ""),
            })
        elif m["category"] == "子代理":
            parts = key.split(":", 2)
            agents.append({
                "name": parts[2] if len(parts) > 2 else m["label"],
                "scope": "项目" if len(parts) > 1 and parts[1] == "project" else "用户级",
                "title": m.get("title", ""),
            })
        elif m["category"] == "钩子":
            hooks.append(m["label"])
    # 从 settings.json 里列出 hook 事件名，比只有文件名直观
    hook_events = []
    for settings, scope_label in ((root / ".claude" / "settings.json", "项目"), (claude_dir / "settings.json", "全局")):
        if settings.is_file():
            try:
                data = json.loads(read_text(settings))
                for ev in (data.get("hooks") or {}):
                    hook_events.append(f"{scope_label} hook：{ev}")
            except Exception:
                pass
    if hook_events:
        hooks = hook_events + [h for h in hooks if "settings.json" not in h]
    mdir = memory_dir(root)
    mem_files = list(mdir.glob("*.md")) if mdir.is_dir() else []
    index = mdir / "MEMORY.md"
    memory = {
        "files": len(mem_files),
        "index_bytes": index.stat().st_size if index.is_file() else 0,
    }
    return {
        "skills": skills,
        "agents": agents,
        "hooks": hooks,
        "memory": memory,
        "rule_count": sum(1 for m in files.values() if m["category"] == "规则"),
    }


# --------------------------------------------------------------------------
# 摘要
# --------------------------------------------------------------------------

def build_digest(added: list, events: list, usage: dict, gate: dict, pending: dict, now=None) -> str:
    now = now or datetime.now()
    today = now.strftime("%Y-%m-%d")
    today_events = [e for e in events if e.get("date") == today]
    lines = [
        f"# 工作流进化摘要 · {now.strftime('%Y-%m-%d %H:%M')}",
        "",
        f"## 本次新增事件（{len(added)} 条）",
    ]
    if added:
        for e in added[:40]:
            lines.append(f"- [{e['category']}] {e['title']} — {e['detail']}")
        if len(added) > 40:
            lines.append(f"- … 另有 {len(added) - 40} 条，见看板")
    else:
        lines.append("- （无：规则/技能/子代理/钩子/记忆/文档/版本都没有变化）")
    lines += ["", f"## 今日事件（{len(today_events)} 条）"]
    if today_events:
        for e in today_events[:40]:
            lines.append(f"- [{e['category']}] {e['title']} — {e['detail']}")
        if len(today_events) > 40:
            lines.append(f"- … 另有 {len(today_events) - 40} 条，见看板")
    else:
        lines.append("- （今天还没有事件）")
    lines += ["", f"## 使用统计（近 {usage.get('days', 14)} 天，{usage.get('sessions', 0)} 个会话）"]
    if usage.get("skills"):
        lines.append("- 技能：" + "，".join(f"{k}×{v}" for k, v in usage["skills"].items()))
    if usage.get("subagents"):
        lines.append("- 子代理 / 编排：" + "，".join(f"{k}×{v}" for k, v in usage["subagents"].items()))
    if not usage.get("skills") and not usage.get("subagents"):
        lines.append("- （没扫到 Skill / Agent 调用）")
    lines += ["", "## 最近门禁"]
    if gate.get("exists"):
        lines.append(f"- {'通过' if gate.get('ok') else '未通过 / 无结论'}（{gate.get('updated', '')}）")
    else:
        lines.append("- 还没有 Stop 门禁日志")
    dirty = {k: v for k, v in pending.items() if v}
    lines += ["", "## 当前未提交"]
    if dirty:
        for repo_name, rows in dirty.items():
            lines.append(f"- {repo_name}：{len(rows)} 行未提交")
    else:
        lines.append("- 工作区干净")
    lines += ["", "看板：work/evolution/index.html", ""]
    return "\n".join(lines)


# --------------------------------------------------------------------------
# 主流程
# --------------------------------------------------------------------------

def run(now=None, days=60, usage_days=14, open_browser=False, root=None, kit_dir=None, claude_dir=None, quiet=False):
    now = now or datetime.now()
    date, tm = now_parts(now)
    root = Path(ROOT if root is None else root)
    kit_dir = KIT_DIR if kit_dir is None else kit_dir
    claude_dir = CLAUDE_DIR if claude_dir is None else claude_dir

    files = collect_files(root=root, kit_dir=kit_dir, claude_dir=claude_dir)

    prev = None
    if SNAPSHOT_FILE.is_file():
        try:
            prev = json.loads(SNAPSHOT_FILE.read_text(encoding="utf-8"))
        except Exception:
            prev = None
    changes = []
    if prev and isinstance(prev.get("files"), dict):
        changes = diff_snapshot(prev["files"], files)

    new_events = snapshot_events(changes, now=now)
    new_events += commit_events("shiftassistant", root, days)
    new_events += commit_events("windows-agent-kit", Path(kit_dir), days)

    events = load_events()
    events, added = append_events(events, new_events)

    save_json(EVENTS_FILE, events)
    save_json(SNAPSHOT_FILE, {"updated": now.isoformat(timespec="seconds"), "files": files})

    inventory = build_inventory(files, root=root, claude_dir=claude_dir)
    pending = {
        "shiftassistant": pending_changes(root),
        "windows-agent-kit": pending_changes(Path(kit_dir)),
    }
    usage = collect_usage(project_slug(root), days=usage_days, claude_dir=claude_dir)
    gate = gate_status()
    generated = now.strftime("%Y-%m-%d %H:%M:%S")

    html_text = render_html(events, inventory, pending, usage, gate, generated, date)
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    tmp = HTML_FILE.with_suffix(".html.tmp")
    tmp.write_text(html_text, encoding="utf-8")
    tmp.replace(HTML_FILE)

    digest = build_digest(added, events, usage, gate, pending, now=now)
    DIGEST_FILE.write_text(digest, encoding="utf-8")

    if not quiet:
        print(digest)
    if open_browser:
        try:
            os.startfile(str(HTML_FILE))  # type: ignore[attr-defined]
        except Exception:
            pass
    return {"added": added, "events": events, "html": str(HTML_FILE), "digest": digest}


def main(argv=None):
    parser = argparse.ArgumentParser(description="工作流进化看板")
    parser.add_argument("--days", type=int, default=60, help="git 历史回看天数（默认 60）")
    parser.add_argument("--usage-days", type=int, default=14, help="会话调用统计回看天数（默认 14）")
    parser.add_argument("--open", action="store_true", help="生成后用默认浏览器打开看板")
    parser.add_argument("--quiet", action="store_true", help="不打印摘要")
    args = parser.parse_args(argv)
    run(days=args.days, usage_days=args.usage_days, open_browser=args.open, quiet=args.quiet)
    return 0


if __name__ == "__main__":
    sys.exit(main())
