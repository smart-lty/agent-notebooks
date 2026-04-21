---
name: agent-discuss
description: Collect independent technical opinions from external agents on one difficult question. The skill reuses session-briefing for clean context, snapshots project-memory when present, runs discussants sequentially, and fails fast on any error.
---

# Agent Discuss

这个 Claude skill 只是薄包装。共享核心在外部 CLI：

```bash
bash "$HOME/.claude/skills/agent-discuss/agent_discuss.sh" ...
```

不要在这个 skill 里手工重写 briefing、project memory 或多轮 orchestrator。

## 它解决什么问题

当用户要的是：

- "把这个难题交给多个 agent 看一下"
- "收集不同 agent 的看法"
- "让 claude / qodercli / codex 都看一遍这个问题"

就用这个 skill。

## 讨论包组成

默认在：

```text
<project>/<state-root>/artifacts/agent-discuss/<timestamp>_<topic>/
```

里面会有：

- `topic.md`
- `context/briefing.md`（`--source none` 时不生成）
- `context/project_memory.md`（如果项目已有 project memory）
- `opinions/<label>.md`（每个 participant 的意见）
- `verdicts.md`

## 默认调用

```bash
bash "$HOME/.claude/skills/agent-discuss/agent_discuss.sh" \
  --project "$PWD" \
  --topic "这里写要讨论的问题" \
  --file /abs/path/to/file1 \
  --source current-claude \
  --briefing-driver qodercli
```

多模型讨论（driver:model 语法）：

```bash
bash "$HOME/.claude/skills/agent-discuss/agent_discuss.sh" \
  --project "$PWD" \
  --topic "这里写要讨论的问题" \
  --source current-claude \
  --participants claude:sonnet,qodercli,codex:gpt-5
```

无 session 上下文的讨论：

```bash
bash "$HOME/.claude/skills/agent-discuss/agent_discuss.sh" \
  --project "$PWD" \
  --source none \
  --topic-file /abs/path/to/topic.md \
  --file /abs/path/to/design.md
```

## 你该怎么用

1. 先和用户确认**一个具体问题**，不要把问题写得太散。
2. 把最关键的相关文件传给 `--file`，或者让用户给一个 `topic.md`。
3. 调用 CLI 生成 discussion packet 并收集 opinions。
4. 如果 CLI 失败：直接告诉用户失败阶段、失败 driver、日志路径。不要继续给综合结论。
5. 如果 CLI 成功：读取 `verdicts.md` 和 `opinions/*.md`，再给用户写综合结论、分歧和建议下一步。

## 设计取舍

- 默认单轮，不做自动 round 2/round 3
- 默认顺序执行 discussant，优先简单和可诊断
- 默认 fail fast，不做"少一个 agent 也继续"的降级

## 不要这样做

- 不要让第二个 discussant 读取第一个 discussant 的输出
- 不要在某个 driver 失败后继续跑剩余 driver
- 不要把 `briefing`、`project memory`、`discussion` 混成一个新摘要层
