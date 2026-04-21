#!/usr/bin/env bash
set -euo pipefail

CLI="$HOME/.local/bin/project-memory"
[ -x "$CLI" ] || {
    echo "Error: project-memory not found. Run: agent-notebook install" >&2
    exit 1
}

exec "$CLI" "$@"
