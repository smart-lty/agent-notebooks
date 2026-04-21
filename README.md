# agent-notebook

给 AI coding agent 加上记忆、交接、和同行评审。三条命令，纯 Shell，不侵入你的工作流。

## 为什么需要这个

你在 Claude Code / Codex / qodercli 里写了一下午代码，关掉终端，明天继续——agent 什么都不记得。想让另一个 agent 接手？你得手动复制上下文。碰到一个技术决策想多问几个模型？只能挨个开 session 问一遍。

`agent-notebook` 把这三件事做成自动化管道。

## 三条命令

| 命令 | 作用 | 典型场景 |
|------|------|---------|
| `session-briefing` | 把当前 agent 会话压缩成一份交接文档 | 结束工作、换 agent 之前 |
| `project-memory` | 把多次交接文档蒸馏成一份长期项目记忆 | 定时任务 / 手动触发 |
| `agent-discuss` | 把一个问题发给多个 agent，各自独立出意见 | 技术决策、代码评审 |

## 快速上手

```bash
git clone https://github.com/yourorg/agent-notebook.git
cd agent-notebook

# 安装
bash install/install_agent_notebook.sh

# 验证
bash verify/verify_agent_notebook.sh

# 初始化项目（在你的项目目录下）
bash install/init_project_notebook_state.sh \
  --project-dir /path/to/your/repo \
  --project-doc docs/README.md

# 或者用元命令
agent-notebook init --project /path/to/your/repo --project-doc docs/README.md
```

前置条件：`bash`、`python3`、`timeout`（macOS 上 `brew install coreutils`），以及至少一个 driver CLI（`claude` / `codex` / `qodercli`）。

项目里如果有 `AGENTS.md`，初始化会优先把它当作稳定项目合同；如果没有，则回退到你传入的 `--project-doc`。也可以显式指定 `--project-contract path/to/contract.md`。

兼容说明：旧名字 `agent-tools` 仍然保留为兼容别名。

## 基本用法

**生成交接文档**

```bash
session-briefing \
  --source current-claude \
  --driver qodercli \
  --project /path/to/repo
```

从当前 Claude Code 会话生成 briefing，用 qodercli 做摘要。另一个 agent 拿到这份文档就能接手，不需要重读你那两万行对话。

如果你在 Codex 里运行，默认 source 会自动切到 `current-codex`；在 Claude 里默认是 `current-claude`。只有跨宿主或离线总结时才需要手动写 `--source`。

**更新项目记忆**

```bash
(cd /path/to/repo && project-memory --driver qodercli)
```

扫描所有未处理的 daily note，增量更新 `current.md`。

**写一条 daily note**

```bash
agent-notebook note \
  --project /path/to/repo \
  --topic talon-sglang
```

这会自动按当前宿主选择 live session source，并把产物写到 `<state-root>/daily_note/YYYY-MM-DD/HHMMSS_{source}_{topic}.md`。

**多 agent 讨论**

```bash
agent-discuss \
  --project /path/to/repo \
  --source current-claude \
  --briefing-driver qodercli \
  --participants claude,qodercli \
  --topic "cache.py 的并发写入策略是否正确" \
  --file src/cache.py
```

每个 agent 独立审阅同一份材料，互相看不到对方的输出，最后汇总成 `verdicts.md`。

和 `session-briefing` 一样，`agent-discuss` 默认也会按当前宿主自动选择 live session source。

## 工作流

```
[ Claude / Codex 会话 ]
         |
         v  session-briefing
[ briefing.md ] ---> 存入 daily_note/
         |
         v  project-memory (定时或手动)
[ current.md ] <--- 下次会话启动时读取
         |
         v  agent-discuss (遇到难题时)
[ verdicts.md ]
```

日常循环：写代码 → 生成 briefing → 沉淀到 project memory → 下次 agent 读 memory。碰到难题就拉 agent-discuss。

## 项目状态目录

所有产出物存在项目根目录的 `.anotes/`：

```
.anotes/
  daily_note/         # 每天的 session briefing
  project_memory/     # 跨 session 的项目记忆
  artifacts/          # session-briefing 和 agent-discuss 的输出
  scripts/            # cron 脚本
```

如果你的项目已有 `.tmp/` 目录在用，不需要迁移——工具会自动检测并继续使用。

## Driver

driver 是一层薄壳，负责把 prompt 交给某个 CLI 执行。自带三个：`claude`、`codex`、`qodercli`。

想加新 driver？往 `~/.local/share/agent-notebook/drivers/` 放一个符合 `AT_*` 环境变量合同的 `.sh` 就行。

**指定模型**

```bash
session-briefing --driver claude --model sonnet ...
project-memory --driver qodercli --model kimi-k2.5 ...
```

**agent-discuss 混搭多个 driver**

```bash
--participants claude:sonnet,qodercli,codex:gpt-5
```

## 可选：Claude / Codex 集成

如果你想把这三个命令注册成 Claude Code 或 Codex 的 skill：

```bash
bash install/install_agent_notebook.sh --with-claude --with-codex
```

这会在 `~/.claude/skills/` 和 `~/.codex/skills/` 放一层薄 wrapper。不装也不影响 CLI 直接使用。

## Package 结构

```
package/
  bin/            # CLI 入口
  core/           # 共享核心（driver、source、lib、prompt 模板）
  integrations/   # Claude / Codex skill wrapper
```

安装后共享核心放在 `~/.local/share/agent-notebook/`，五个 shim 放在 `~/.local/bin/`：

- `session-briefing`
- `project-memory`
- `agent-discuss`
- `agent-notebook`
- `agent-tools`（兼容别名）

## 文档

- [安装与卸载](./docs/INSTALL.md)
- [项目初始化与 daily note 工作流](./docs/PROJECT_INIT.md)
- [架构设计](./docs/DESIGN.md)

## License

MIT
