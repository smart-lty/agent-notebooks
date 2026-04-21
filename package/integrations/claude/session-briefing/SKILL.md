---
name: session-briefing
description: Generate a neutral, structured briefing from the current Claude conversation or from a saved Claude/Codex session JSONL file. Use when the user asks for a briefing, handoff, controllable compact, state card, session memory seed, multi-agent context package, or a reusable summary that preserves exact numbers, file paths, decisions, unresolved items, and user constraints.
---

# Session Briefing

生成一份可复用的 `briefing.md`，让另一个 agent 不用重读整段线程也能接手工作。它是手工、可控、可落盘的 briefing，不是 Claude 内建 compact。

这个 Claude skill 是一个薄包装。核心实现统一走外部 CLI：

```bash
bash "$HOME/.claude/skills/session-briefing/session_briefing.sh" ...
```

不要在当前线程里手工重写一遍 briefing；默认调用外部 CLI。

## 常用调用

当前 Claude 会话：

```bash
bash "$HOME/.claude/skills/session-briefing/session_briefing.sh" \
  --source current-claude \
  --driver qodercli \
  --project "$PWD"
```

当前 Codex 会话：

```bash
bash "$HOME/.claude/skills/session-briefing/session_briefing.sh" \
  --source current-codex \
  --driver qodercli \
  --project "$PWD"
```

指定 session 文件：

```bash
bash "$HOME/.claude/skills/session-briefing/session_briefing.sh" \
  --source file \
  --source-file /path/to/session.jsonl \
  --driver qodercli \
  --project "$PWD"
```

使用特定 driver 和 model：

```bash
bash "$HOME/.claude/skills/session-briefing/session_briefing.sh" \
  --source current-claude \
  --driver claude \
  --model kimi-k2.5 \
  --project "$PWD"
```

## 参数约定

- `--source current-claude|current-codex|file`：选择 session source
- `--source-file /path/to/session.jsonl`：当 `--source file` 时指定输入文件
- `--source-type auto|claude|codex|gemini`：指定 source 的类型标签
- `--driver qodercli|codex|claude`：选择由哪个 CLI 生成 briefing（v1 alias: `--backend`）
- `--model MODEL`：模型覆盖（例如 `kimi-k2.5`、`sonnet`）
- `--topic "..."`：用于默认目录命名
- `--output /path/to/briefing.md`：显式指定输出路径
- `--state-root .anotes|.tmp`：显式指定状态根目录
- `--timeout-seconds N`：限制 driver 最大运行时长
- `--keep-meta`：成功时也保留 `briefing.meta.json`
- `--keep-run-log`：成功时也保留 `{driver}.run.log`

必须分清两层语义：

- `source` 表示"读谁的 session"
- `driver` 表示"由谁来写 briefing"

## Briefing 结构速查

产出的 briefing 必须包含以下 7 段，按此顺序：

1. **工作目标** — 1-2 句话，当前 session 在解决什么
2. **关键决策和已完成的工作** — 按时间顺序，每条一句话
3. **关键数据和指标** — 精确数字，不近似；长表格放 Appendix
4. **当前状态** — 区分：已解决 / 用户选择搁置 / 尚未解决
5. **各方观点记录** — 平等呈现，不评判
6. **相关文件** — 被修改的、被读取的、关键代码位置
7. **约束和偏好** — 用户原话

## 中立性规则

briefing 是记录员视角，不是分析师视角。禁用带偏向性的措辞：

- "用户纠正了 agent" → "用户提出了不同看法"
- "agent 承认错误" → "agent 更新了方案"
- "正确的做法是" → "用户/agent 认为应该"

## 使用原则

- 默认优先调用外部 `session-briefing` CLI，不要把长 session 再塞回当前线程总结。
- 默认输出到 `<project>/<state-root>/artifacts/session-briefings/.../briefing.md`。
- `--project` 应传项目根目录（优先用 `git rev-parse --show-toplevel`），不要盲目用 `$PWD`。
- briefing 必须保持 neutral、clean、complete：保留精确数字、文件路径、关键原话、验证边界和未解决问题。

## 不要这样做

- 不要把这个 skill 解释成 Claude 内建 compact。
- 不要把"已验证""只写了代码""只是讨论过"混在一起。
- 不要为了简短丢掉关键数字、路径、原话和未决问题。
