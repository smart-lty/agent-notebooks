#!/usr/bin/env bash
set -euo pipefail

CLI="$HOME/.local/bin/session-briefing"
[ -x "$CLI" ] || {
    echo "Error: session-briefing not found. Run: agent-notebook install" >&2
    exit 1
}

exec "$CLI" "$@"
