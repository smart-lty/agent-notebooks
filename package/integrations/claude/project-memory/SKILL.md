---
name: project-memory
description: Update repo-local project memory from daily note briefings. This Claude wrapper is thin and delegates to the project state scripts initialized by agent-notebook.
---

# Project Memory

这个 Claude skill 只是薄包装，不在 `~/.claude/skills` 里维护另一套核心逻辑。

项目级共享核心应该在工作区里：

```text
<state-root>/project_memory/CONTRACT.md
<state-root>/project_memory/UPDATE_PROMPT.md
<state-root>/project_memory/current.md
<state-root>/project_memory/state.json
<state-root>/scripts/update_project_memory.sh
```

其中 `<state-root>` 默认是 `.anotes/`（新项目）或 `.tmp/`（旧项目）。

如果这些文件还不存在，先按 `agent-notebook init` 创建它们。

## 默认调用

在项目根目录或其子目录中：

```bash
bash "$HOME/.claude/skills/project-memory/project_memory.sh" \
  --driver qodercli \
  --timeout-seconds 600
```

使用特定 driver 和 model：

```bash
bash "$HOME/.claude/skills/project-memory/project_memory.sh" \
  --driver claude \
  --model kimi-k2.5
```

## 什么时候用

出现这些请求时使用它：

- "更新 project memory"
- "把今天的 daily note 并入当前状态"
- "重建 current memory"
- "跑一次 project memory refresh"

如果用户要的是单次 handoff、thread briefing 或 controllable compact，用 `session-briefing`，不要拿 project memory 代替。

## 设计边界

- `project_memory` 只维护跨 session 的当前状态，不是 session 日志。
- daily note 是输入层；`current.md` 是收敛后的状态层。
- 默认增量更新；只有用户明确要求或主线明显漂移时才 `--rebuild`。

## 不要这样做

- 不要在 skill 里再维护一套独立 prompt 或脚本。
- 不要把 `project_memory` 做成周报/月报系统。
- 不要把 daily note 里的中间态直接写成长期稳定事实。
