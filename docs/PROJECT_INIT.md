# 项目级初始化：project memory 与 daily note

这份说明只处理项目级共享层，不处理 `~/.codex/skills` 或 `~/.claude/skills` 的安装。

## 1. 前置条件

- 项目里已经有一份稳定项目合同。优先推荐 `AGENTS.md`
- 项目里已经有一份稳定主线文档
- 你已经先安装过 `agent-notebook`

初始化命令：

```bash
bash install/init_project_notebook_state.sh \
  --project-dir /path/to/repo \
  --project-doc docs/README.md
```

默认状态根是 `.anotes`。

如果项目没有 `AGENTS.md`，初始化会默认把 `--project-doc` 当作稳定项目合同。

如果你想显式指定另一份合同文件：

```bash
agent-notebook init \
  --project /path/to/repo \
  --project-doc docs/README.md \
  --project-contract docs/ARCHITECTURE.md
```

如果你希望继续沿用旧 `.tmp` 工作流：

```bash
bash install/init_project_notebook_state.sh \
  --project-dir /path/to/repo \
  --project-doc docs/README.md \
  --state-root .tmp
```

如果你希望后续默认 driver 和 timeout 一起写进项目脚本：

```bash
bash install/init_project_notebook_state.sh \
  --project-dir /path/to/repo \
  --project-doc docs/README.md \
  --driver qodercli \
  --timeout-seconds 600
```

如果你更喜欢用元命令，也可以直接：

```bash
agent-notebook init --project /path/to/repo --project-doc docs/README.md
```

旧名字 `agent-tools init` 仍然可用，但文档默认统一写 `agent-notebook`。

## 2. 初始化后会得到什么

项目里会新增：

```text
<state-root>/daily_note/
<state-root>/project_memory/CONTRACT.md
<state-root>/project_memory/UPDATE_PROMPT.md
<state-root>/project_memory/current.md
<state-root>/project_memory/state.json
<state-root>/scripts/update_project_memory.sh
<state-root>/scripts/run_project_memory_cron.sh
```

公开默认时，`<state-root>` 是 `.anotes`；兼容旧项目时可以是 `.tmp`。

## 3. daily note 命名合同

daily note 路径固定为：

```text
<state-root>/daily_note/YYYY-MM-DD/HHMMSS_{source}_{topic}.md
```

说明：

- `source` 取 `codex` 或 `claude`
- `topic` 用简短 kebab-case 或 snake-ish slug
- 成功产物默认只保留最终 `.md`

## 4. 如何写一条 daily note

推荐直接用元命令：

```bash
agent-notebook note \
  --project /path/to/repo \
  --topic topic
```

这会自动：

- 解析当前项目的 `<state-root>`
- 按宿主环境选择 live session source
- 生成符合合同的 daily note 文件名

默认文件名形如：

```text
<state-root>/daily_note/YYYY-MM-DD/HHMMSS_{source}_{topic}.md
```

如果你想直接控制底层 `session-briefing`，再用下面这种方式。

以 Codex 当前会话为例：

```bash
PROJECT=/path/to/repo
STATE_ROOT=.anotes
DAY=$(date +%F)
STAMP=$(date +%H%M%S)
mkdir -p "$PROJECT/$STATE_ROOT/daily_note/$DAY"

session-briefing \
  --source current-codex \
  --driver qodercli \
  --project "$PROJECT" \
  --output "$PROJECT/$STATE_ROOT/daily_note/$DAY/${STAMP}_codex_topic.md"
```

如果当前会话来自 Claude，把 `--source current-codex` 改成 `--source current-claude`，文件名里的 `codex` 改成 `claude`。

如果你就在当前宿主里运行，也可以直接省略 `--source`：

- Codex 里默认会用 `current-codex`
- Claude 里默认会用 `current-claude`

如果你的项目还在用 `.tmp`，把 `STATE_ROOT=.anotes` 改成 `STATE_ROOT=.tmp` 即可。

## 5. 如何更新 project memory

在项目根目录里：

```bash
project-memory --driver qodercli --timeout-seconds 600
```

或者直接调项目脚本：

```bash
STATE_ROOT=.anotes
bash "$STATE_ROOT/scripts/update_project_memory.sh" \
  --project-dir "$(pwd)" \
  --driver qodercli \
  --timeout-seconds 600
```

增量模式会只处理 `state.json` 里还没记录过的 daily notes。

如果你明确要重建：

```bash
project-memory --driver qodercli --timeout-seconds 600 --rebuild
```

## 6. 定时运行 project memory

仓库内 wrapper：

```bash
/path/to/repo/.anotes/scripts/run_project_memory_cron.sh
```

推荐的 crontab 条目：

```cron
0 4 * * * /path/to/repo/.anotes/scripts/run_project_memory_cron.sh >> /path/to/repo/.anotes/project_memory/cron.log 2>&1
```

直接追加到当前用户 crontab 的一条命令：

```bash
(crontab -l 2>/dev/null; echo '0 4 * * * /path/to/repo/.anotes/scripts/run_project_memory_cron.sh >> /path/to/repo/.anotes/project_memory/cron.log 2>&1') | crontab -
```

建议先做一遍近似 cron 的 no-op smoke：

```bash
env -i HOME="$HOME" PATH="$HOME/.local/bin:/usr/local/bin:/usr/bin:/bin" \
  /path/to/repo/.anotes/scripts/run_project_memory_cron.sh
```

如果当天没有新的 daily note，预期输出是：

```text
No daily notes selected. Nothing to update.
```

并且退出码应为 `0`。

如果你的项目还在用 `.tmp`，把上面的 `.anotes` 全部替换成 `.tmp` 即可。
