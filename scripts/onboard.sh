#!/usr/bin/env bash
# 开工注入：把「现场状态 + 开工 SOP + 主会话调度」打进每次新会话的开头。
# 由 .claude/settings.json 的 SessionStart hook 调用；stdout 会进上下文。
#
# 注意：这里只吐「现场 + 短规则」，不重复吐 AGENTS.md 全文 ——
# AGENTS.md 由 Claude 自动加载（或按需读），重复注入只会把上下文撑爆，
# 重走当年 405KB 的老路。调度块要短：每条都是「不靠记性」的硬约定。
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"

echo "===== 开工现场（自动注入）====="
echo "--- 最近 8 条提交 ---"
git --no-pager log --oneline -8 2>/dev/null || echo "(无 git 历史)"
echo "--- 当前分支 ---"
git branch --show-current 2>/dev/null || echo "(不在 git 仓库)"
echo "--- 未提交改动 ---"
git status --short 2>/dev/null || true
echo "--- 当前版本（pubspec）---"
grep -m1 '^version:' app/pubspec.yaml 2>/dev/null || echo "(读不到 pubspec)"

echo ""
echo "===== 开工 SOP（照做，别跳）====="
echo "1) 读 AGENTS.md 的开工 SOP；"
echo "2) 按任务只读一个 topic（docs/decisions/ 对应文件）；"
echo "3) 报技能：这次用哪几个、为什么；"
echo "4) 动第一行代码前想清楚。"

echo ""
echo "===== 主会话调度（照做，不等提醒）====="
echo "- 你是主会话：只做沟通、方案、拆批、验收、收尾；大段读取 / 长命令 / 实现交子代理或新会话。"
echo "- 用户批准的多批次方案含 ≥2 个自包含批次 → 动手前主动开第一批（桌面 App 用 start_session，context fresh、use_worktree:false），并列出剩余批次。"
echo "- 单点执行交子代理（workbench:scout / workbench:verifier / workbench:reviewer / workbench:implementer）；大改或多文件跑全量门禁 → 新会话。"
echo "- 子代理 / 新会话回报 ≤2KB，长材料落盘给路径；主会话用 git show --stat / git status + 门禁原始输出核实，不凭汇报放行。"
echo "- 细节与模板：personal-workbench 插件的 main-session 技能；交接文件：work/MAIN-SESSION.md。"
if [ -f work/MAIN-SESSION.md ]; then
  echo ""
  echo "--- work/MAIN-SESSION.md（前 30 行）---"
  head -n 30 work/MAIN-SESSION.md
else
  echo "- 还没有 work/MAIN-SESSION.md：开工时按 main-session 技能模板建一份。"
fi
