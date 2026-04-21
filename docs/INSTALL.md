# 安装与卸载

## 最小安装

```bash
bash install/install_agent_notebook.sh
```

装完之后你会得到：

- `~/.local/share/agent-notebook/` — 共享核心（driver、source、lib、prompt 模板）
- `~/.local/bin/session-briefing` — session briefing CLI
- `~/.local/bin/agent-discuss` — agent discuss CLI
- `~/.local/bin/project-memory` — project memory CLI
- `~/.local/bin/agent-notebook` — 元命令（install / init / verify / uninstall）
- `~/.local/bin/agent-tools` — 兼容别名

确保 `~/.local/bin` 在你的 `PATH` 里。

## 带 Claude / Codex 集成

如果你希望在 Claude Code 或 Codex 里把这三个工具注册成 skill：

```bash
bash install/install_agent_notebook.sh --with-claude --with-codex
```

这会在 `~/.claude/skills/` 和 `~/.codex/skills/` 里放一层薄 wrapper。不装也不影响 CLI 使用。

## 自定义路径

```bash
bash install/install_agent_notebook.sh \
  --bin-dir /custom/bin \
  --core-dir /custom/share/agent-notebook \
  --claude-home /custom/.claude \
  --codex-home /custom/.codex
```

## 覆盖安装

默认如果目标已存在会直接报错退出。要覆盖：

```bash
bash install/install_agent_notebook.sh --force
```

## 验证

```bash
agent-notebook verify
```

带项目和集成一起验：

```bash
agent-notebook verify \
  --project /path/to/repo \
  --claude-home ~/.claude \
  --codex-home ~/.codex
```

验证内容：

- 共享 core 文件是否完整
- 五个 shim 是否可执行
- `session-briefing --help`、`agent-discuss --list-drivers`、`project-memory --help`
- 可选的 Claude / Codex skill wrapper
- 项目级 `update_project_memory.sh --help`
- 项目级 `run_project_memory_cron.sh` 的空跑路径

## 卸载

```bash
agent-notebook uninstall
```

只删除全局 core 和 shim。加 `--with-claude --with-codex` 会一起删掉 skill wrapper。

项目里的 `.anotes/` 或 `.tmp/` **不会被删除**。

## 前置条件

| 依赖 | 说明 |
|------|------|
| `bash` | 必需 |
| `python3` | 必需，用于模板渲染和 note 选择 |
| `timeout` 或 `gtimeout` | 必需，macOS 上 `brew install coreutils` |
| `claude` / `codex` / `qodercli` | 至少装一个你要用的 driver |
