#!/usr/bin/env bash
# Stop hook 包装：把 hook 的 stdin 转给 scripts/stop_verify.py。
# 逻辑都在 Python 里（可单测）；这里只负责找 python、透传 stdin/stdout。
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
if command -v python >/dev/null 2>&1; then
  PY=python
elif command -v python3 >/dev/null 2>&1; then
  PY=python3
else
  # 找不到 python 就放行，不拦着主会话结束
  exit 0
fi
exec "$PY" "$root/scripts/stop_verify.py"
