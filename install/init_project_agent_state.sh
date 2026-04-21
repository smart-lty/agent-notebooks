#!/usr/bin/env bash
# Compatibility wrapper - delegates to agent-notebook init
set -euo pipefail

usage() {
    cat <<'EOF'
Usage:
  init_project_agent_state.sh --project-dir DIR --project-doc RELPATH [options]

This is a v1-compatible wrapper. For v2, use:
  agent-notebook init --project DIR --project-doc RELPATH [--state-root .anotes|.tmp]

Options:
  --project-dir DIR         Project root to initialize
  --project-doc RELPATH     Mainline doc path relative to project root
  --project-contract RELPATH
                            Stable project contract path relative to project root
  --state-root NAME         State directory. Default: auto-detect
  --backend NAME            Default driver (v1 alias for --driver)
  --driver NAME             Default driver: qodercli | claude | codex
  --bin-dir DIR             Directory containing the agent-notebook shim
  --timeout-seconds N       Default timeout. Default: 600
  --force                   Replace existing files
  -h, --help                Show this help
EOF
}

ARGS=()
BIN_DIR=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --project-dir) PROJECT_DIR="$2"; ARGS+=(--project "$2"); shift 2 ;;
        --project-doc) PROJECT_DOC="$2"; ARGS+=(--project-doc "$2"); shift 2 ;;
        --project-contract) ARGS+=(--project-contract "$2"); shift 2 ;;
        --backend|--driver) ARGS+=(--driver "$2"); shift 2 ;;
        --state-root) ARGS+=(--state-root "$2"); shift 2 ;;
        --bin-dir) BIN_DIR="$2"; shift 2 ;;
        --timeout-seconds) ARGS+=(--timeout-seconds "$2"); shift 2 ;;
        --force) ARGS+=(--force); shift ;;
        -h|--help) usage; exit 0 ;;
        *) echo "Unknown option: $1" >&2; usage >&2; exit 1 ;;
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
    echo "Error: agent-notebook not installed. Run install_agent_notebook.sh first." >&2
    exit 1
}

exec "$BIN" init "${ARGS[@]}"
