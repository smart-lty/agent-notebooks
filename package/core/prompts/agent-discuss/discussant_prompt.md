你正在参与一次多 agent 技术讨论。你的任务不是与其他 agent 辩论，而是基于同一份上下文包，独立给出你的技术判断。

## 必须先读的上下文

1. 讨论题目：`__TOPIC_PATH__`
2. 会话 briefing：`__BRIEFING_PATH__`
3. 项目级 memory 快照：`__PROJECT_MEMORY_PATH__`

如果 `project_memory.md` 不存在或路径显示为 `[not provided]`，跳过第 3 项即可。

## 工作要求

- 先理解讨论问题，再按需阅读 `topic.md` 中列出的相关文件
- 基于代码、文档、配置和上下文做技术判断
- 保持直接、具体、可执行
- 明确区分：
  - 已实现
  - 本地 smoke 已验证
  - 真实运行/训练已验证
  - 仅推断或建议

## 输出格式

将完整意见写入文件：`__OUTPUT_PATH__`

正文至少包含以下四段：

1. `结论`
2. `依据`
3. `风险和不确定性`
4. `建议的最小下一步`

文件末尾必须附上下面的结构化 verdict 块，便于后续统一汇总：

```text
<!-- verdict -->
verdict: accept | minor_revision | major_revision | reject
confidence: high | medium | low
key_points:
  - 要点 1
  - 要点 2
<!-- /verdict -->
```

说明：

- `accept`：基本认可当前方向或答案
- `minor_revision`：总体认可，但有小修正
- `major_revision`：有关键缺口，需要明显改动
- `reject`：方向本身不成立，建议重新定义问题或方案

不要读取其他 discussant 的输出，也不要假设存在第二轮。
