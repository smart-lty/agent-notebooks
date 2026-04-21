---
name: agent-discuss
description: Collect independent opinions from external coding agents on a difficult question. Prepares a clean discussion packet, runs discussants sequentially, and fails fast on any error.
---

# Agent Discuss

核心实现在 `~/.local/share/agent-notebook/`，本 skill 只是薄 wrapper。

## 调用

```bash
agent-discuss \
  --project "$PWD" \
  --topic "讨论问题" \
  --file /abs/path/to/file \
  --source current-codex \
  --briefing-driver qodercli
```

多模型讨论：

```bash
agent-discuss \
  --project "$PWD" \
  --topic "讨论问题" \
  --source current-codex \
  --participants claude:sonnet,qodercli,codex:gpt-5
```

常用参数：

- `--topic "..."` 或 `--topic-file PATH`
- `--file PATH` (可重复)
- `--source current-claude|current-codex|file|none`
- `--briefing-driver qodercli|codex|claude`
- `--participants auto|driver[:model],...`
- `--timeout-seconds N`
- `--list-drivers`
