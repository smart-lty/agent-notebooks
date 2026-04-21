#!/usr/bin/env bash
# Compatibility wrapper - delegates to agent-notebook install
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PKG_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
AGENT_NOTEBOOK_BIN="$PKG_ROOT/package/bin/agent-notebook"

[ -x "$AGENT_NOTEBOOK_BIN" ] || {
    echo "Error: agent-notebook binary not found at $AGENT_NOTEBOOK_BIN" >&2
    exit 1
}

exec "$AGENT_NOTEBOOK_BIN" install --source "$PKG_ROOT/package" "$@"
