# agent-notebook v2 设计文档

[TOC]

## 1. 背景

当前这套工具在 v1 阶段已经把三条能力打成一个最小可用包：

- `session-briefing`
- `project-memory`
- `agent-discuss`

v1 的核心特点是：

- `session-briefing` 和 `agent-discuss` 的共享核心当前放在 `Codex skill` 目录里
- `Claude skill` 只做薄 wrapper
- 项目级状态放在工作区 `.tmp/`
- `project-memory` 的核心放在项目内 `.tmp/project_memory` 与 `.tmp/scripts`

这套设计已经能在当前私有工作流中正常工作，但它还不够适合直接拿去开源发布。主要问题不在功能本身，而在于：

- 全局安装布局仍然带有明显的 `Codex-first` 痕迹
- 包的分发层和项目运行时状态层耦合得太紧
- 面向公开用户时，项目状态目录名 `.tmp` 不够语义化
- 模型选择、driver 扩展、安装校验这些“开源分发必需项”还不够清晰

本设计文档的目标不是推翻 v1 已经验证过的工作流，而是给出一个 **适合公开发布的 v2 结构**：

- **当前已有项目不必迁移**
- **未来公开发布默认使用 `.anotes/`**
- **核心实现从 `~/.codex/skills` 中抽离**
- **仍然保持 simple / fail fast / thin wrapper**

## 2. 设计目标

公开发布时，对外名称统一为 `agent-notebook`；旧名字 `agent-tools` 只保留为兼容别名。

v2 的目标只有五个：

1. 把 `agent-notebook` 做成一个可安装、可分享、可验证的独立工具包
2. 保留三条核心能力，不引入额外产品层
3. 让项目运行时状态目录对公开用户更语义化，默认使用 `.anotes/`
4. 保持对现有 `.tmp/` 项目的兼容，不强迫迁移
5. 继续坚持 `simple is best` 和 `fail fast`

## 3. 非目标

以下内容不属于 v2 MVP：

- 不做 Web UI
- 不做复杂的插件市场
- 不做多层摘要系统
- 不做自动并行 discussant 调度
- 不做 named agent registry
- 不把当前项目强制迁移到 `.anotes/`

## 4. 核心原则

### 4.1 分清三层

v2 必须明确区分三层：

1. **Distribution Layer**
   负责工具包安装到用户 home 目录
2. **Integration Layer**
   负责和 `Claude` / `Codex` 的 skill 目录做薄集成
3. **Project State Layer**
   负责项目里的 daily note、project memory、artifacts、repo-local scripts

这三层不能再混写。

### 4.2 共享核心 + 薄 wrapper

- 共享核心应该放在独立的全局安装目录
- `Claude` / `Codex` 侧只保留薄 wrapper
- 项目级脚本仍然留在项目里

### 4.3 Fail Fast

任何关键步骤失败都直接退出：

- driver 未安装
- source 无法解析
- 输出文件为空
- verdict block 缺失
- memory 输出不符合合同

v2 不做静默降级，不做“差不多继续”。

### 4.4 Public Default 与 Legacy Compatibility 分离

对外发布默认使用 `.anotes/`，但这不等于强制迁移当前所有项目。

更准确的规则是：

- **新初始化项目**：默认使用 `.anotes/`
- **已有 `.tmp/` 项目**：继续按 `.tmp/` 运行
- **命令解析层**：自动检测 `.anotes/` 或 `.tmp/`

## 5. 目录设计

### 5.1 全局安装目录

公开发布的 v2 共享核心建议安装到：

```text
~/.local/share/agent-notebook/
  drivers/
  sources/
  prompts/
    session-briefing/
    agent-discuss/
    project-memory/
  lib/
  templates/
  integrations/
  VERSION
```

说明：

- `drivers/`：不同 CLI 的 driver adapter
- `sources/`：不同 session source resolver
- `prompts/`：按 skill 分目录存放共享 prompt 模板
- `lib/`：共享 shell library
- `templates/`：项目初始化模板
- `integrations/`：用于生成或安装 Claude/Codex wrapper 的模板
- `VERSION`：发布版本号

全局 shim 放在：

```text
~/.local/bin/
  session-briefing
  project-memory
  agent-discuss
  agent-notebook
  agent-tools
```

其中：

- 前三个是稳定入口
- `agent-notebook` 是安装、初始化、验证等主元命令入口
- `agent-tools` 保留为兼容别名

### 5.2 可选集成目录

如果用户开启集成安装，则额外创建：

```text
~/.claude/skills/
  session-briefing/
  project-memory/
  agent-discuss/

~/.codex/skills/
  session-briefing/
  project-memory/
  agent-discuss/
```

这些目录里的内容只应该是 thin wrapper，不得再维护第二套核心实现。

### 5.3 项目状态目录

#### 公开默认目录

对外发布默认项目状态根目录：

```text
<project>/.anotes/
```

推荐结构：

```text
.anotes/
  daily_note/
    YYYY-MM-DD/
      HHMMSS_{source}_{topic}.md
  project_memory/
    CONTRACT.md
    UPDATE_PROMPT.md
    current.md
    state.json
  artifacts/
    session-briefings/
    agent-discuss/
  scripts/
    update_project_memory.sh
    run_project_memory_cron.sh
```

#### 兼容旧目录

对已有项目继续兼容：

```text
<project>/.tmp/
```

并沿用当前已验证子路径：

```text
.tmp/daily_note/
.tmp/project_memory/
.tmp/artifacts/
.tmp/scripts/
```

#### 设计取舍

这里的关键点不是把 `.tmp` 全部废弃，而是：

- **公开默认值** 用 `.anotes`
- **现有私有工作流** 保持 `.tmp`
- **子目录语义尽量不变**

也就是说，v2 主要改的是“状态根目录名”，不是把内部布局整套推倒重来。

## 6. 状态根目录解析规则

为了同时支持 `.anotes/` 和 `.tmp/`，所有工具都必须通过统一解析规则获得 `STATE_ROOT`。

优先级如下：

1. 显式参数 `--state-root DIR`
2. 环境变量 `AGENT_TOOLS_STATE_ROOT`
3. 若 `<project>/.anotes` 存在，则使用 `.anotes`
4. 否则若 `<project>/.tmp` 存在，则使用 `.tmp`
5. 若都不存在，默认使用 `.anotes`

这条规则有两个好处：

- 不需要强制项目写额外配置文件
- 现有 `.tmp/` 项目能无缝继续运行

### 6.1 可选项目配置

默认不要求项目配置文件。

但为了避免“改默认 driver / model / 主线文档路径就得重新 init”，v2 可以支持一个 **可选** 的 shell-sourceable 配置文件：

```text
<state-root>/config
```

它只允许保存少量稳定默认值，例如：

```bash
AT_DEFAULT_DRIVER=qodercli
AT_DEFAULT_MODEL=
AT_DEFAULT_TIMEOUT=600
AT_PROJECT_DOC=docs/README.md
```

设计边界：

- 它是 optional override，不是必需层
- 没有这个文件时，所有命令仍然必须可运行
- 不允许把复杂策略、命名 agent registry 或多环境矩阵塞进这里
- 命令行显式参数永远优先于 config

## 7. Driver 与 Source 设计

### 7.1 Driver 设计

v2 仍然保留 `driver` 这一层，但目标是 **最小抽象**，不是做插件平台。

driver 的职责只有一件事：

- 把一段 prompt 交给某个 CLI
- 把最终文本输出写到约定位置

driver 放在：

```text
~/.local/share/agent-notebook/drivers/<name>.sh
```

例如：

- `claude.sh`
- `codex.sh`
- `qodercli.sh`

driver 只接收标准化输入，不自己理解 `session-briefing`、`project-memory` 或 `agent-discuss` 的业务语义。

#### Driver 合同

统一环境变量前缀使用 `AT_`：

- `AT_PROMPT`
- `AT_OUTPUT`
- `AT_RUN_LOG`
- `AT_TIMEOUT`
- `AT_PROJECT_DIR`
- `AT_MODEL`
- `AT_ALLOW_TOOLS`

统一退出语义：

- `0`：成功
- `124`：超时
- 其他非零：driver 失败

#### 共享调用层

所有 skill 和项目脚本都不应直接手写 `case "$driver"` 来调用不同 CLI。

v2 应提供共享库：

```text
~/.local/share/agent-notebook/lib/run_agent.sh
```

最小接口分成两个层次：

1. `run_agent()`
   这是三条工具都共享的核心调用函数
2. `parse_agent_spec()`
   这是 `agent-discuss` 专用辅助函数，用于解析 `driver[:model]`

也就是说：

- `run_agent()` 是通用核心
- `parse_agent_spec()` 不是所有工具都必须依赖的全局抽象

建议接口如下：

```bash
run_agent \
  --driver qodercli \
  --project-dir "$PROJECT_DIR" \
  --prompt "$PROMPT" \
  --output "$TMP_OUTPUT" \
  --run-log "$RUN_LOG" \
  --timeout "$TIMEOUT_SECONDS" \
  --model "$MODEL" \
  --allow-tools "$ALLOW_TOOLS"
```

`run_agent()` 的职责：

- 校验 driver script 是否存在
- 设置 `AT_*` 环境变量
- 调用 `drivers/${driver}.sh`
- 原样返回 driver 的退出码

`parse_agent_spec()` 的职责：

- 输入：`driver[:model]`
- 输出：`driver`、`model`、`label`

例如：

```text
claude:sonnet   -> driver=claude   model=sonnet   label=claude_sonnet
qodercli        -> driver=qodercli model=""       label=qodercli
codex:gpt-5     -> driver=codex    model=gpt-5    label=codex_gpt-5
```

#### reference driver 实现

下面给一个简化版 `claude.sh` 示例，说明 driver 合同应如何落地：

```bash
#!/usr/bin/env bash
set -euo pipefail

TIMEOUT_BIN="$(command -v timeout || command -v gtimeout || true)"
[ -n "$TIMEOUT_BIN" ] || {
    echo "Error: neither timeout nor gtimeout is available" >&2
    exit 1
}

command -v claude >/dev/null 2>&1 || {
    echo "Error: claude is not installed or not in PATH" >&2
    exit 1
}

if [ -n "${AT_MODEL:-}" ]; then
    MODEL_ARGS=(--model "$AT_MODEL")
else
    MODEL_ARGS=()
fi

"$TIMEOUT_BIN" "$AT_TIMEOUT" bash -lc '
    cd "$1"
    printf "%s" "$2" | claude \
        --print \
        --output-format text \
        --no-session-persistence \
        --dangerously-skip-permissions \
        "${@:6}" \
        --add-dir "$1" \
        > "$3" 2> "$4"
' _ \
    "$AT_PROJECT_DIR" \
    "$AT_PROMPT" \
    "$AT_OUTPUT" \
    "$AT_RUN_LOG" \
    "$AT_ALLOW_TOOLS" \
    "${MODEL_ARGS[@]}"
```

这个例子要表达的不是具体 flag 细节，而是三个合同：

- `AT_MODEL` 是可选值，driver 自己决定怎样 conditionally passthrough
- timeout fallback 由 driver 自己处理
- stdout 写结果，stderr 写 run log，退出码原样上传

#### 安全说明

v2 必须显式承认有些 driver 需要非交互危险标志，例如：

- `codex`: `--dangerously-bypass-approvals-and-sandbox`
- `claude`: `--dangerously-skip-permissions`
- `qodercli`: `--yolo`

这是因为 sub-agent / sidecar worker 一般不能在运行中等待交互确认。

设计规则：

- 危险 flag 由 **driver** 负责封装，不由调用方每次重复拼接
- 文档和安装说明必须明确提示这一点
- 不允许 driver 在未记录到文档的情况下偷偷加入新的高风险 flag
- 如果某个 driver 支持更安全的非交互模式，可以在后续版本替换，但默认仍然要保证可自动执行

#### 不要做的事

- 不要把 driver 写成 agent registry
- 不要把 state root 解析逻辑塞进 driver
- 不要在 driver 内部做 silent fallback

### 7.2 Source 设计

source 用于解析 session 输入源，例如：

- `current-claude`
- `current-codex`
- `file`

source adapter 放在：

```text
~/.local/share/agent-notebook/sources/<name>.sh
```

每个 source 只负责：

- 输出一个可读的 session file 路径
- 或在失败时直接退出

session 类型标签由两种方式确定：

1. 用户显式传 `--source-type`
2. 否则由 source 名称推断

这样可以避免为了 source 再设计一层复杂 metadata 协议。

#### Source 接口

source adapter 建议暴露两个函数：

```bash
resolve_current_session
session_type_label
```

合同如下：

- `resolve_current_session`
  - 成功时向 stdout 打印绝对路径
  - 失败时返回非零
- `session_type_label`
  - 向 stdout 打印人类可读标签，例如 `Claude Code`、`Codex`

示例：

```bash
#!/usr/bin/env bash

resolve_current_session() {
    local sid
    sid=$(tail -1 "$HOME/.claude/history.jsonl" | python3 -c 'import json,sys; print(json.loads(sys.stdin.readline())["sessionId"])')
    find "$HOME/.claude/projects" -name "${sid}.jsonl" -type f | head -1
}

session_type_label() {
    printf '%s\n' 'Claude Code'
}
```

调用层应只依赖这两个接口，不直接依赖具体 source 内部实现。

### 7.3 Shared Library

除了 `run_agent.sh` 之外，v2 还应有两份共享库：

```text
lib/run_agent.sh
lib/resolve_state_root.sh
lib/resolve_source.sh
```

职责分别是：

- `run_agent.sh`
  - `run_agent()`
  - `parse_agent_spec()`，仅供 `agent-discuss` 需要时使用
- `resolve_state_root.sh`
  - 实现第 6 节里的 `STATE_ROOT` 选择规则
- `resolve_source.sh`
  - 统一 source adapter 加载与 source-type 推断

## 8. 模型选择设计

v2 应该支持模型选择，但不应该为此引入一整套重协议。

因此建议分两种情况：

### 8.1 单 driver 命令

对于 `session-briefing` 和 `project-memory`：

- 使用显式参数 `--driver`
- 可选 `--model`

例如：

```bash
session-briefing --driver claude --model sonnet
project-memory --driver qodercli --model kimi-k2.5
```

### 8.2 多 participant 命令

对于 `agent-discuss`，参与者列表允许紧凑语法：

```text
driver[:model]
```

例如：

```text
claude:sonnet,qodercli,codex:gpt-5
```

这样做的原因是：

- `agent-discuss` 需要一次传多个参与者
- `driver[:model]` 在这里是有收益的
- 但没必要把三条工具都强制改成“agent spec 语言”

这是比“全局 agent = driver + model 语法”更轻的设计。

## 9. 三个工具的 v2 设计

### 9.1 session-briefing

#### 职责

- 从 session source 读取上下文
- 生成一份 neutral briefing
- 默认写入项目状态根目录下的 `artifacts/session-briefings`

#### 推荐参数

```bash
session-briefing \
  --project /path/to/repo \
  --source current-codex \
  --driver qodercli \
  --model kimi-k2.5
```

#### 关键合同

- `source` 和 `driver` 必须是两个维度
- 对 `current-claude/current-codex` 先 snapshot 再 summarization
- 默认成功后不保留 sidecar
- daily note 仍然遵循：

```text
YYYY-MM-DD/HHMMSS_{source}_{topic}.md
```

### 9.2 agent-discuss

#### 职责

- 生成 discussion packet
- 顺序调用多个 discussant
- 验证每个 opinion
- 生成 `verdicts.md`

#### 推荐参数

```bash
agent-discuss \
  --project /path/to/repo \
  --source current-codex \
  --briefing-driver qodercli \
  --participants claude:sonnet,qodercli,codex:gpt-5 \
  --timeout-seconds 600
```

如果用户明确没有可用 session context，也应允许：

```bash
agent-discuss \
  --project /path/to/repo \
  --source none \
  --topic-file /path/to/topic.md \
  --file /path/to/a.py
```

这里的边界是：

- `--source none` 必须显式传入
- 默认仍然优先使用 briefing
- 一旦选择 `--source none`，discussion packet 中不生成 `briefing.md`
- 该模式更适合“只有 topic + files，没有 session source”的场景

#### 关键合同

- 默认仍然是单轮、顺序执行
- 某个 discussant 失败就直接终止
- 所有 discussant 读取同一个 packet
- 不允许 discussant 彼此读取对方输出
- 当 participant 出现重复 driver 但 model 不同时，输出文件必须使用唯一 label：

```text
opinions/claude_sonnet.md
opinions/claude_kimi-k2.5.md
opinions/codex_gpt-5.md
```

- label 的生成逻辑由 `parse_agent_spec()` 统一提供，不能在 `agent-discuss` 主流程里再手写一套

### 9.3 project-memory

#### 职责

- 从 daily note 增量更新 `current.md`
- 维护 `state.json`
- 支持 `incremental` 与 `rebuild`

#### 推荐参数

```bash
project-memory \
  --project /path/to/repo \
  --driver qodercli \
  --timeout-seconds 600
```

#### 关键合同

- `processed_notes` 记录相对 `daily_note/` 根目录的路径
- 新 note 没有明确关闭证据时，不移除旧 open loop
- `current.md` 只保留“当前仍然重要”的项目状态

## 10. 安装与初始化

### 10.1 全局安装

v2 应提供一个统一安装入口，例如：

```bash
agent-notebook install
```

或对应 shell installer：

```bash
install.sh
```

如果最终保留 meta-command，则需要把子命令接口写死，而不是同时维持两套模糊入口。

推荐接口：

```bash
agent-notebook install [--with-claude] [--with-codex]
agent-notebook init --project /path/to/repo [--state-root .anotes|.tmp]
agent-notebook verify [--project /path/to/repo]
agent-notebook uninstall
agent-notebook migrate-state --from .tmp --to .anotes
agent-notebook --version
```

安装职责：

- 安装共享核心到 `~/.local/share/agent-notebook`
- 安装 shim 到 `~/.local/bin`
- 可选安装 `Claude` / `Codex` wrapper
- 做 prerequisite check

#### prerequisite check

至少检查：

- `bash`
- `python3`
- `timeout` 或 `gtimeout`
- 选中的 driver 是否可执行

#### 可选集成

例如：

```bash
agent-notebook install --with-claude --with-codex
```

如果用户不需要 skill 集成，只装全局 CLI 即可。

#### version 与 uninstall

开源发布至少需要：

- `VERSION` 文件
- `agent-notebook --version`
- `agent-notebook uninstall`

`uninstall` 的职责只应覆盖：

- 全局 core
- shim
- 可选安装的 integration wrapper

它不应默认删除项目内 `.anotes/` 或 `.tmp/` 状态目录。

### 10.2 项目初始化

项目初始化应显式允许选择状态根目录名：

```bash
agent-notebook init --project /path/to/repo
```

默认行为：

- 初始化到 `<project>/.anotes`

兼容行为：

```bash
agent-notebook init --project /path/to/repo --state-root .tmp
```

这样：

- 新用户默认得到 `.anotes`
- 现有工作流仍然可以继续用 `.tmp`

如果 `v1 -> v2` CLI 参数名发生变化，例如：

- `--backend` -> `--driver`

则文档必须明确说明这是 breaking change，并提供一行迁移映射说明。

#### 初始化产物

无论 `.anotes` 还是 `.tmp`，都应初始化：

- `daily_note/`
- `project_memory/`
- `scripts/update_project_memory.sh`
- `scripts/run_project_memory_cron.sh`

### 10.3 验证

v2 必须保留一条明确的 verify 路径：

```bash
agent-notebook verify
```

验证至少覆盖：

- driver/source 是否可发现
- shim 是否可执行
- `session-briefing --help`
- `agent-discuss --list-drivers`
- `project-memory --help`
- `run_project_memory_cron.sh` no-op 路径

## 11. 定时任务设计

项目内仍然保留 repo-local wrapper：

```text
<state-root>/scripts/run_project_memory_cron.sh
```

原因：

- cron 不应直接塞长命令
- cron 不应依赖交互 shell PATH
- wrapper 更容易做 no-op smoke

推荐 crontab：

```cron
0 4 * * * /path/to/repo/.anotes/scripts/run_project_memory_cron.sh >> /path/to/repo/.anotes/project_memory/cron.log 2>&1
```

legacy `.tmp` 项目则对应为：

```cron
0 4 * * * /path/to/repo/.tmp/scripts/run_project_memory_cron.sh >> /path/to/repo/.tmp/project_memory/cron.log 2>&1
```

## 12. 迁移策略

v2 不应采用“强制 clean break”。

推荐迁移策略如下：

### 12.1 对当前私有项目

- 不做自动迁移
- 默认继续使用 `.tmp`
- 仅在全局 core 抽离后把 wrapper 指向新 core

### 12.2 对新公开用户

- 默认初始化到 `.anotes`
- 不要求理解历史 `.tmp` 语义

### 12.3 对未来需要迁移的项目

如果以后确实需要把某个项目从 `.tmp` 搬到 `.anotes`，应作为显式迁移工具单独实现，例如：

```bash
agent-notebook migrate-state --from .tmp --to .anotes
```

而不是把迁移逻辑偷偷塞进普通命令。

### 12.4 CLI 参数迁移

对已有 v1 用户，应明确提供至少这些映射：

- `--backend` -> `--driver`
- `--briefing-backend` -> `--briefing-driver`

同时保留一条设计原则：

- v2 不因为“术语更准确”就偷偷改掉 CLI 而不写迁移说明

## 13. 为什么公开默认选 `.anotes`

面向开源社区时，`.anotes` 比 `.tmp` 更合适，原因主要有三点：

1. `.tmp` 更像临时目录，语义上不强调“这是长期维护的 agent notebook / project memory”
2. `.anotes` 更容易让新用户理解这里存放的是 agent 产物与项目状态
3. 它能把“公开分发默认命名”与“现有私有项目历史命名”明确区分开

但这里必须强调：

`.anotes` 是 **公开默认**，不是对 `.tmp` 的否定。

## 14. 推荐的 v2 实施顺序

为了控制风险，v2 应按下面顺序推进：

1. 先把共享核心从 `~/.codex/skills` 抽到 `~/.local/share/agent-notebook`
2. 保留现有 `.tmp` 项目可运行
3. 引入统一 `STATE_ROOT` 解析逻辑
4. 再补 `.anotes` 默认初始化
5. 最后再整理对外 README、install、verify、uninstall

不要反过来先大规模改命名、改目录、改协议。

## 15. 已知 v1 问题，v2 必修

以下问题应明确列入 v2 必修清单：

1. `session_briefing_cli.sh` 中 GNU-only 的 `find -printf`
2. `agent_discuss_cli.sh` 中空数组在 `set -u` 下的展开风险
3. `agent_discuss_cli.sh` 对 `$HOME/.codex/skills/session-briefing` 的硬编码引用
4. 某些 backend 有 `gtimeout` fallback，某些没有，timeout 行为不一致
5. `project-memory` 当前把 driver 调用逻辑 inline 在脚本里，没有复用共享调用层

这些问题本身不要求推翻 v1 架构，但它们必须在 v2 落地时被系统修掉。

## 16. 最终结论

`agent-notebook` v2 的正确方向不是：

- “把现有所有东西推倒重来”

而是：

- “把当前已验证工作流抽成一个可发布的独立工具包”
- “对新用户提供更语义化的 `.anotes/` 默认目录”
- “对旧项目保留 `.tmp/` 兼容”

一句话概括：

**v2 应该重构 distribution layer，而不是强制重写现有 project state layer。**
