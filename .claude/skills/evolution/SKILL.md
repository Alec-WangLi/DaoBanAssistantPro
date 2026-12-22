---
name: evolution
description: '倒班助手Pro 的工作流进化看板：一条命令扫描规则/技能/子代理/钩子/记忆/文档/版本的变化 + git 提交史 + 近 14 天 Skill/Agent 调用统计 + 门禁结果，生成 work/evolution/index.html 静态看板与 digest-latest.md 摘要。Use when 用户问「工作流最近改了什么 / 每天在进化什么 / 看看进化看板 / 每日摘要 / 规则记忆技能变化」。'
---

# 工作流进化看板

> 自建、只读、本地静态页：不需要常驻服务，不修改任何被观察的文件；产物都在 `work/evolution/`（`work/` 已 gitignore）。

## 怎么跑

```bash
python scripts/evolution_digest.py          # 扫描 + 追加事件 + 写看板与摘要（约 1 秒）
python scripts/evolution_digest.py --open   # 写完用默认浏览器打开 work/evolution/index.html
python scripts/evolution_digest.py --days 90 --usage-days 30   # 调回看窗口
```

产物：
- `work/evolution/index.html` — 自包含看板（内联 CSS/JS，无外部请求）：顶部统计卡、分类筛选（规则/技能/子代理/钩子/记忆/文档/版本/门禁/代码）、搜索框、按日期分组的时间线；右栏是技能清单、子代理清单、钩子、记忆索引、使用统计、最近门禁、当前未提交。
- `work/evolution/digest-latest.md` — 本次摘要（本次新增事件、今日事件、使用统计、门禁、未提交），可直接当每日简报。
- `work/evolution/events.json` — 事件库（只追加、按 id 去重，上限 5000 条）。
- `work/evolution/snapshot.json` — 上次扫描的文件指纹，用来算「这次变了什么」。

## 它观察什么（数据源）

1. **文件快照 diff**：全局 `~/.claude/CLAUDE.md`、`~/.claude/settings.json`、`~/.claude/skills/*/SKILL.md`、`~/.claude/agents/*.md`；kit 的 `templates/agent-rules.md` 与 `setup/*.ps1|py`；项目的 `AGENTS.md`、`.claude/settings.json`、`.claude/skills/*`、`.claude/agents/*`、`scripts/*`（onboard / 门禁 / stop-verify / consolidate-memory）、`docs/decisions|standards|changelog/*.md`、`app/pubspec.yaml` 的 version；Claude auto-memory 的 `memory/*.md`。
2. **git 提交史**：`shiftassistant` 与 `windows-agent-kit` 两个仓库（默认近 60 天、最多 150 条），按改动文件归类（规则 > 钩子 > 技能 > 子代理 > 文档 > 代码）。
3. **使用统计**：`~/.claude/projects/<项目 slug>/*.jsonl` 近 14 天里的 `Skill` / `Agent` / `Task` / `Workflow` / `start_session` 调用次数（有文件数 300、总量 120MB 上限，超了会在结果里标 truncated）。
4. **门禁**：`work/tmp/stop-verify.log` 最近一次 Stop 门禁（通过 / 未通过 / 还没跑过）。

## 第一次跑与日常

- 第一次没有 `snapshot.json`：只建基线，不产生「新增」刷屏事件；时间线先由 git 历史填充。
- 之后每次跑：只记录相对上次快照的变化（新增 / 更新 / 移除，含行数变化与标题）。
- 想每天自动看一次：在桌面 App 里用 `/loop` 让它按天跑（例：`/loop 1d python scripts/evolution_digest.py`），或自己定一个 Windows 计划任务；不要把它挂进 SessionStart/Stop hook（会拖慢开会）。
- 两个仓库的未提交改动只显示在「当前未提交」面板，不混进时间线。

## 注意

- 星号 / 隐私：只读本地文件，不联网；看板里会出现文件路径与 commit 主题，分享截图前自己过一眼。
- 改这个脚本后跑 `python scripts/test_evolution_digest.py`（10 条用例）和 `python scripts/test_stop_verify.py`、`python scripts/test_pretooluse_gate.py` 确认没碰坏别的门禁。
- 看板文件在 `work/` 下，不进 git；想留档就把 `work/evolution/events.json` 另存或定期备份。
