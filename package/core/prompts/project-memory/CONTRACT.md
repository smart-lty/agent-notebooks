# Project Memory Contract

## 目标

`project_memory` 是跨 session 的动态项目记忆层。

它的职责不是保真保存所有对话，而是：

- 基于稳定合同和新增 daily notes
- 维护一份可持续更新的 `current.md`
- 维护一份机器可读的 `state.json`

## 输入

默认输入只有四类：

1. 项目合同（默认优先 `AGENTS.md`；如果项目没有，则使用初始化时指定的稳定文档）
2. 主线文档
3. `<state-root>/project_memory/current.md`
4. 本次待处理的 `<state-root>/daily_note/YYYY-MM-DD/*.md`

`state.json` 只负责记录处理进度，不作为事实真相源。

## 输出

只更新两个文件：

1. `<state-root>/project_memory/current.md`
2. `<state-root>/project_memory/state.json`

不要创造新的摘要层级。

## current.md 结构

`current.md` 只保留这些段落：

1. 当前主线
2. 当前状态
3. 稳定决策
4. 当前 Open Loops
5. 下一步最小动作
6. Sources

## 更新规则

- 只保留“现在仍然重要”的内容，不写滚动日志。
- 明确区分：
  - 已实现
  - 本地 smoke 已通过
  - 真实训练或运行已验证
  - donor 历史证据
  - 仅计划
- donor 证据不能写成当前仓库结果。
- 当前真实状态优先于旧 daily note 中的中间态。
- 如果 daily note 与当前工作区事实冲突，以当前工作区稳定文件为准。
- 每条重要结论尽量带 source note 或稳定文件来源。

## state.json 规则

- `processed_notes` 记录已经并入 memory 的 daily note 相对路径
- `processed_notes` 统一记录相对 `<state-root>/daily_note/` 根目录的路径，例如 `2026-03-26/foo.md`
- `last_processed_date` 记录最近一次处理到的日期
- `last_updated` 记录最近一次成功更新时间

## 模式

默认支持两种模式：

- `incremental`：只处理尚未并入的 daily notes
- `rebuild`：基于 `state.json` 已记录 notes 重新生成 `current.md`

## 不要这样做

- 不要把 `project_memory` 写成 session 日志。
- 不要重建 day/week/month 多级摘要系统。
- 不要跳过项目合同和主线文档直接总结 daily note。
- 不要把用户临时提法直接提升成稳定事实。
- 不要把当前没验证到的层级写成“已验证”。
