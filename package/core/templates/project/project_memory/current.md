# Project Memory

## 当前主线

- [待初始化] 以 `__PROJECT_CONTRACT_LABEL__` 和主线文档为准。

## 当前状态

- `project_memory` 已初始化，但还没有吸收任何 daily note。

## 稳定决策

- `project_memory` 只保留跨 session 仍然重要的当前状态，不写滚动日志。
- `processed_notes` 必须记录相对 `__DAILY_NOTE_ROOT__/` 根目录的路径。

## 当前 Open Loops

- 还没有第一条 daily note 进入 `project_memory`。

## 下一步最小动作

- 先生成一条符合命名合同的 daily note。
- 再运行一次 `__UPDATE_SCRIPT__`。

## Sources

- `__PROJECT_CONTRACT_REL__`
- `__PROJECT_DOC_REL__`
