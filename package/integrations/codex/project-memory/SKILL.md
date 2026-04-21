---
name: project-memory
description: Update repo-local project memory from daily note briefings. Delegates to the project state scripts initialized by agent-notebook.
---

# Project Memory

核心实现在项目工作区内，本 skill 只是薄 wrapper。

## 调用

```bash
project-memory --driver qodercli --timeout-seconds 600
```

## 什么时候用

- "更新 project memory"
- "把今天的 daily note 并入当前状态"
- "重建 current memory" (`--rebuild`)
