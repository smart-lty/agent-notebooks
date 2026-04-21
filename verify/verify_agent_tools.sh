#!/usr/bin/env bash
# Compatibility wrapper - delegates to agent-notebook verify
set -euo pipefail

ARGS=()
BIN_DIR=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --project-dir) ARGS+=(--project "$2"); shift 2 ;;
        --codex-home) ARGS+=(--codex-home "$2"); shift 2 ;;
        --claude-home) ARGS+=(--claude-home "$2"); shift 2 ;;
        --bin-dir) BIN_DIR="$2"; ARGS+=(--bin-dir "$2"); shift 2 ;;
        --core-dir) ARGS+=(--core-dir "$2"); shift 2 ;;
        -h|--help)
            cat <<'EOF'
Usage:
  verify_agent_tools.sh [options]

This is a v1-compatible wrapper. For v2, use:
  agent-notebook verify [--project DIR] [--bin-dir DIR] [--core-dir DIR]

Options:
  --project-dir DIR     Initialized project root to verify
  --claude-home DIR     Claude integration root to verify
  --codex-home DIR      Codex integration root to verify
  --bin-dir DIR         Shim directory. Default: ~/.local/bin
  --core-dir DIR        Core install directory. Default: ~/.local/share/agent-notebook
  -h, --help            Show this help
EOF
            exit 0
            ;;
        *) echo "Unknown option: $1" >&2; exit 1 ;;
    esac
done

resolve_bin() {
    if [ -n "${AGENT_NOTEBOOK_BIN:-}" ]; then
        printf '%s\n' "$AGENT_NOTEBOOK_BIN"
        return 0
    fi
    if [ -n "${AGENT_TOOLS_BIN:-}" ]; then
        printf '%s\n' "$AGENT_TOOLS_BIN"
        return 0
    fi
    if [ -n "$BIN_DIR" ]; then
        if [ -x "$BIN_DIR/agent-notebook" ]; then
            printf '%s\n' "$BIN_DIR/agent-notebook"
        else
            printf '%s\n' "$BIN_DIR/agent-tools"
        fi
        return 0
    fi
    if command -v agent-notebook >/dev/null 2>&1; then
        command -v agent-notebook
        return 0
    fi
    if command -v agent-tools >/dev/null 2>&1; then
        command -v agent-tools
        return 0
    fi
    if [ -x "$HOME/.local/bin/agent-notebook" ]; then
        printf '%s\n' "$HOME/.local/bin/agent-notebook"
    else
        printf '%s\n' "$HOME/.local/bin/agent-tools"
    fi
}

BIN="$(resolve_bin)"
[ -x "$BIN" ] || {
    echo "Error: agent-notebook not installed" >&2
    exit 1
}

exec "$BIN" verify "${ARGS[@]}"
