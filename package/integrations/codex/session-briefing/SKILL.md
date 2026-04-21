---
name: session-briefing
description: Generate a neutral, structured briefing from the current conversation or from a saved Claude/Codex session JSONL file. Use when the user asks for a briefing, handoff, controllable compact, state card, session memory seed, multi-agent context package, or a reusable summary that preserves exact numbers, file paths, decisions, unresolved items, and user constraints.
---

# Session Briefing

生成一份可复用的 `briefing.md`。核心实现在 `~/.local/share/agent-notebook/`，本 skill 只是薄 wrapper。

## 调用

```bash
session-briefing \
  --source current-codex \
  --driver qodercli \
  --project "$PWD"
```

使用特定 driver 和 model：

```bash
session-briefing \
  --source current-codex \
  --driver claude \
  --model kimi-k2.5 \
  --project "$PWD"
```

常用参数：

- `--source current-claude|current-codex|file`
- `--source-file PATH` (when `--source file`)
- `--driver qodercli|codex|claude`
- `--model MODEL`
- `--topic "..."`
- `--output PATH`
- `--timeout-seconds N`
- `--list-drivers`

参数语义：`source` = 读谁的 session，`driver` = 由谁写 briefing。
