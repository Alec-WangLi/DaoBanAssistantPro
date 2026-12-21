#!/usr/bin/env bash
# PreToolUse(Bash) 门禁包装：只有真正执行 `git commit` / `git tag`（创建标签）的 Bash 命令
# 才跑 `scripts/verify-done.sh --full`；失败时以退出码 2 真正拦截本次调用。
#
# 为什么不用 `.claude/settings.json` 里的 `"if": "Bash(git commit*)"`：该键不在 hooks
# 公开 schema 内（只有 type/command/timeout），实测被忽略 —— 每条 Bash 都会触发一次
# `verify-done --full`（transcript 605 次 Bash 触发 142 次，输出常 >360KB 被落盘）。
# 为什么失败要 `exit 2`：Claude Code 的 PreToolUse 只有退出码 2 才真正拦截，exit 1 只提示。
#
# stdin：Claude Code 传入的 JSON（含 tool_input.command）；其他命令直接 exit 0、不跑任何东西。
# `git tag` 通过门禁后再跑一次 `scripts/consolidate-memory.sh`（只报告、恒 0）。
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
input="$(cat)"
case "$input" in
  *git*) ;;
  *) exit 0 ;;
esac

PY=""
for cand in python python3; do
  if command -v "$cand" >/dev/null 2>&1 && "$cand" -c "import sys" >/dev/null 2>&1; then
    PY="$cand"
    break
  fi
done
[ -n "$PY" ] || exit 0

kinds="$(printf '%s' "$input" | "$PY" "$root/scripts/pretooluse_gate.py" classify 2>/dev/null)" || exit 0
[ -n "$kinds" ] || exit 0

run_verify() {
  local log="$root/work/tmp/pretooluse-gate.log"
  mkdir -p "$root/work/tmp"
  bash "$root/scripts/verify-done.sh" --full >"$log" 2>&1
  local rc=$?
  if [ "$rc" -ne 0 ]; then
    {
      echo "⛔ PreToolUse 门禁：verify-done.sh --full 未通过（exit $rc），本次 git commit / git tag 已拦截。"
      grep -nE '❌|\[E\]|Failing tests|Some tests failed|issues found|Expected:|Actual:' "$log" | tail -n 30
      echo "--- 输出末尾 ---"
      tail -n 20 "$log"
      echo "（完整输出：work/tmp/pretooluse-gate.log）"
    } >&2
    return 2
  fi
  tail -n 3 "$log"
  return 0
}

if printf '%s\n' "$kinds" | grep -qxE 'commit|tag'; then
  run_verify || exit 2
fi

if printf '%s\n' "$kinds" | grep -qx tag; then
  bash "$root/scripts/consolidate-memory.sh" || true
fi
exit 0
