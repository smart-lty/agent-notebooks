#!/usr/bin/env bash
set -euo pipefail

CLI="$HOME/.local/bin/agent-discuss"
[ -x "$CLI" ] || {
    echo "Error: agent-discuss not found. Run: agent-notebook install" >&2
    exit 1
}

exec "$CLI" "$@"
