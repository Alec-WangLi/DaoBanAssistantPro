#!/usr/bin/env bash
# 体检：AGENTS.md 体积预警 + 找出最该归档的段落；顺带报告 Claude auto-memory 体积。
# 只报告、不动文件 —— 自动改 AGENTS.md / 记忆容易改坏，归档由 AI 照这份报告做。
# 由 .claude/settings.json 的 PreToolUse(Bash) → scripts/pretooluse-gate.sh 在 git tag 时提醒一次。
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"

AGENTS="AGENTS.md"
WARN_KB=32
HARD_KB=35

check_agents() {
  if [ ! -f "$AGENTS" ]; then
    echo "没找到 AGENTS.md，跳过瘦身检查。"
    return
  fi

  bytes=$(wc -c < "$AGENTS")
  kb=$((bytes / 1024))

  echo "===== AGENTS.md 体积 ====="
  echo "当前 ${kb} KB（${bytes} 字节）；预算 ≤${HARD_KB} KB，预警线 ${WARN_KB} KB。"

  if [ "$kb" -lt "$WARN_KB" ]; then
    echo "✅ 健康。"
    return
  fi

  if [ "$kb" -ge "$HARD_KB" ]; then
    echo "🚨 已经超过 ${HARD_KB} KB 预算 —— 当年 405KB 就是这么来的，尽快归档。"
  else
    echo "⚠️  逼近预算，该归档了。"
  fi

  echo ""
  echo "体积最大的段落（归档候选，按从大到小）："
  echo "  把陈年细节/长坑搬进 docs/decisions/<主题>.md，AGENTS.md 只留一行指针。"
  echo ""
  awk '
    /^## / { if (title != "") print len, title; title = substr($0,4); len = 0; next }
    { len += length($0) + 1 }
    END { if (title != "") print len, title }
  ' "$AGENTS" | sort -rn | head -5 | while read -r len title; do
    printf "  %6d 字符   %s\n" "$len" "$title"
  done
}

check_auto_memory() {
  # Claude Desktop / Claude Code 的 auto-memory：~/.claude/projects/<slug>/memory/
  # slug = 项目绝对路径里每个非字母数字字符换成 '-'（C:\a\b -> C--a-b）
  local wroot slug memdir index bytes count
  wroot="$(cygpath -m "$root" 2>/dev/null || printf '%s' "$root")"
  slug="$(printf '%s' "$wroot" | sed 's/[^A-Za-z0-9]/-/g')"
  memdir="$HOME/.claude/projects/$slug/memory"
  index="$memdir/MEMORY.md"

  echo ""
  echo "===== Claude auto-memory ====="
  echo "目录：$memdir"
  if [ ! -d "$memdir" ]; then
    echo "（没有 auto-memory 目录，跳过。）"
    return
  fi
  count=$(find "$memdir" -maxdepth 1 -name '*.md' 2>/dev/null | wc -l | tr -d ' ')
  if [ -f "$index" ]; then
    bytes=$(wc -c < "$index")
    echo "MEMORY.md ${bytes} 字节；记忆文件 ${count} 个。"
    if [ "$bytes" -ge 16384 ]; then
      echo "⚠️  索引 MEMORY.md ≥16KB：该合并重复、删过时条目（consolidate-memory）。"
    elif [ "$bytes" -ge 8192 ]; then
      echo "ℹ️  索引偏大（≥8KB），有空可以合并一轮。"
    else
      echo "✅ 健康。"
    fi
  else
    echo "有 ${count} 个文件，但没有 MEMORY.md 索引 —— 补一份（每行一条指针）。"
  fi
}

check_agents
check_auto_memory

echo ""
echo "（本脚本只预警、不拦截，退出码恒为 0。）"
exit 0
