#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""PreToolUse(Bash) 门禁包装脚本 scripts/pretooluse-gate.sh 的分类器。

从 stdin 读 Claude Code 的 PreToolUse JSON，取 tool_input.command，判断这条 Bash 命令
里有没有真正执行 `git commit` 或 `git tag`（创建标签）。输出每行一个 kind：
commit / tag；没有则什么都不输出。

为什么要自己分词而不是看 `"if": "Bash(git commit*)"`：该键不在 hooks 公开 schema 内，
实测被忽略 —— 每条 Bash 都会触发 verify-done --full（605 次 Bash 触发 142 次）。

用法（由 pretooluse-gate.sh 调用）：
    echo '<json>' | python scripts/pretooluse_gate.py classify
"""
from __future__ import annotations

import json
import re
import shlex
import sys

SEPARATORS = {";", "&&", "||", "|", "&", "(", ")", "\n", "{", "}"}
ENV_ASSIGN = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*=")
GIT_OPTS_WITH_ARG = {
    "-C", "-c", "--git-dir", "--work-tree", "--namespace", "--config-env", "--super-prefix",
}
TAG_LIST_FLAGS = {"-l", "--list", "-i", "--ignore-case", "--omit-empty", "--color", "--no-color"}
TAG_LIST_PREFIXES = ("--sort=", "--format=", "--column")
TAG_LIST_WITH_ARG = {"--contains", "--no-contains", "--merged", "--no-merged", "--points-at", "--sort", "--format"}
TAG_CREATE_FLAGS = {"-a", "--annotate", "-s", "--sign", "-u", "--local-user", "-m", "--message", "-F", "--file", "-f", "--force"}
TAG_CREATE_WITH_ARG = {"-u", "--local-user", "-m", "--message", "-F", "--file"}
TAG_NO_TRIGGER_FLAGS = {"-d", "--delete", "-v", "--verify"}


def _find_heredocs(line: str) -> list[tuple[int, int, str]]:
    """找一行里引号外的 heredoc 标记（<<EOF / <<'EOF' / <<-EOF），返回 (start, end, delim)。"""
    found: list[tuple[int, int, str]] = []
    i, n = 0, len(line)
    quote = ""
    while i < n:
        ch = line[i]
        if quote:
            if ch == "\\" and quote == '"':
                i += 2
                continue
            if ch == quote:
                quote = ""
            i += 1
            continue
        if ch in ("'", '"'):
            quote = ch
            i += 1
            continue
        if ch == "\\":
            i += 2
            continue
        if line.startswith("<<<", i):
            # here-string（`<<< 'a'`）不是 heredoc：跳过整段三个 `<`，否则下一个 `<`
            # 会和第三个 `<` 凑成 `<<` 被当成 heredoc，把后面的行全吞进「正文」——
            # `grep x <<< 'a'\ngit commit -m x` 就这样漏检（2026-12-21 同批发现）。
            i += 3
            continue
        if line.startswith("<<", i):
            j = i + 2
            if j < n and line[j] == "-":
                j += 1
            while j < n and line[j] in " \t":
                j += 1
            if j < n and line[j] in ("'", '"'):
                q = line[j]
                k = line.find(q, j + 1)
                if k < 0:
                    i += 2
                    continue
                delim = line[j + 1 : k]
                found.append((i, k + 1, delim))
                i = k + 1
                continue
            m = re.match(r"[A-Za-z_][A-Za-z0-9_]*", line[j:])
            if m:
                delim = m.group(0)
                found.append((i, j + len(delim), delim))
                i = j + len(delim)
                continue
        i += 1
    return found


def strip_heredocs(command: str) -> str:
    """把 heredoc 的正文与结束行删掉（正文里的 `git commit` 不是命令）。"""
    lines = command.split("\n")
    out: list[str] = []
    i, n = 0, len(lines)
    while i < n:
        line = lines[i]
        markers = _find_heredocs(line)
        if not markers:
            out.append(line)
            i += 1
            continue
        newline = line
        for start, end, _ in reversed(markers):
            newline = newline[:start] + " " * (end - start) + newline[end:]
        out.append(newline)
        i += 1
        for _, _, delim in markers:
            while i < n and lines[i].strip() != delim:
                out.append("")
                i += 1
            if i < n:
                out.append("")
                i += 1
    return "\n".join(out)


def _split_newlines(tokens: list[str]) -> list[str]:
    """把含换行的 token 拆开：换行是命令分隔符，不能和相邻标点粘在一起。

    shlex 的 punctuation_chars 会把相邻标点并成一个 token —— `&&\\n` 变 `'&&\\n'`，
    而 strip_heredocs 删掉正文后留下的空行会变成 `'\\n\\n\\n'`。`_simple_commands`
    只认 `tok in SEPARATORS`（单字符），于是 `cat > f <<'EOF' … EOF\\ngit commit`
    里的 cat 与 git commit 被当成同一条命令（命令名是 cat），整条 commit 被漏掉
    （2026-12-21 实踩：B 批自己的提交就没触发钩子）。
    """
    out: list[str] = []
    for tok in tokens:
        if "\n" not in tok:
            out.append(tok)
            continue
        parts = tok.split("\n")
        for idx, part in enumerate(parts):
            if idx > 0:
                out.append("\n")
            if part:
                out.append(part)
    return out


def tokenize(command: str) -> list[str]:
    lex = shlex.shlex(command, posix=True, punctuation_chars=";&|()\n")
    lex.whitespace_split = True
    lex.whitespace = " \t\r"
    lex.commenters = ""
    return _split_newlines(list(lex))


def _simple_commands(tokens: list[str]):
    cur: list[str] = []
    for tok in tokens:
        if tok in SEPARATORS:
            if cur:
                yield cur
            cur = []
        else:
            cur.append(tok)
    if cur:
        yield cur


def _git_subcommand(args: list[str]) -> tuple[str | None, list[str]]:
    i = 0
    while i < len(args) and args[i].startswith("-"):
        opt = args[i]
        i += 2 if opt in GIT_OPTS_WITH_ARG else 1
    if i < len(args):
        return args[i], args[i + 1 :]
    return None, []


def _tag_creates(args: list[str]) -> bool:
    listing = False
    create = False
    positional: list[str] = []
    i = 0
    while i < len(args):
        a = args[i]
        if a == "--":
            positional.extend(args[i + 1 :])
            break
        if a in TAG_LIST_FLAGS or any(a.startswith(p) for p in TAG_LIST_PREFIXES):
            listing = True
            i += 1
            continue
        if a in TAG_LIST_WITH_ARG:
            listing = True
            i += 1 if "=" in a else 2
            continue
        if re.match(r"^-n\d*$", a):
            listing = True
            i += 1
            continue
        if a in TAG_NO_TRIGGER_FLAGS:
            return False
        if a in TAG_CREATE_FLAGS:
            create = True
            i += 2 if a in TAG_CREATE_WITH_ARG else 1
            continue
        if a.startswith("-"):
            i += 1
            continue
        positional.append(a)
        i += 1
    if listing:
        return False
    return create or bool(positional)


def _classify_tokens(tokens: list[str]) -> list[str]:
    kinds: list[str] = []
    for cmd in _simple_commands(tokens):
        i = 0
        while i < len(cmd) and ENV_ASSIGN.match(cmd[i]):
            i += 1
        while i < len(cmd) and cmd[i] in ("env", "command", "time"):
            i += 1
            while i < len(cmd) and (ENV_ASSIGN.match(cmd[i]) or cmd[i].startswith("-")):
                i += 1
        if i >= len(cmd) or cmd[i] != "git":
            continue
        sub, rest = _git_subcommand(cmd[i + 1 :])
        if sub == "commit" and "commit" not in kinds:
            kinds.append("commit")
        elif sub == "tag" and _tag_creates(rest) and "tag" not in kinds:
            kinds.append("tag")
    return kinds


def _fallback(command: str) -> list[str]:
    kinds: list[str] = []
    if re.search(r"(?:^|[;&|(\n])\s*(?:[A-Za-z_][A-Za-z0-9_]*=\S*\s+)*git\s+(?:-\S+\s+)*commit\b", command):
        kinds.append("commit")
    if re.search(r"(?:^|[;&|(\n])\s*(?:[A-Za-z_][A-Za-z0-9_]*=\S*\s+)*git\s+(?:-\S+\s+)*tag\s+[^-\s]", command):
        kinds.append("tag")
    return kinds


def classify(command: str) -> list[str]:
    if not command or not command.strip():
        return []
    try:
        tokens = tokenize(strip_heredocs(command))
    except ValueError:
        return _fallback(command)
    return _classify_tokens(tokens)


def main(argv: list[str]) -> int:
    if len(argv) < 2 or argv[1] != "classify":
        print("用法：pretooluse_gate.py classify < hook.json", file=sys.stderr)
        return 64
    # 不能用 sys.stdin.read()：Windows 上默认按控制台代码页解码，中文提交信息会直接
    # UnicodeDecodeError，包装脚本拿不到结果就会把门禁静默跳过。一律按 UTF-8 读字节。
    raw = sys.stdin.buffer.read().decode("utf-8", errors="replace")
    try:
        data = json.loads(raw)
    except Exception:
        return 0
    if not isinstance(data, dict):
        return 0
    tool_input = data.get("tool_input")
    if not isinstance(tool_input, dict):
        return 0
    command = tool_input.get("command")
    if not isinstance(command, str):
        return 0
    for kind in classify(command):
        print(kind)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
