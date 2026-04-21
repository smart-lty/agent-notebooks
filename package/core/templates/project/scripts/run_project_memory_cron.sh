#!/usr/bin/env bash

set -euo pipefail

PROJECT_DIR="__PROJECT_DIR__"
DRIVER="__DRIVER__"
TIMEOUT_SECONDS="__TIMEOUT_SECONDS__"

export PATH="$HOME/.local/bin:/usr/local/bin:/usr/bin:/bin"

# Resolve the update script location via STATE_ROOT detection
AGENT_NOTEBOOK_ROOT="${AGENT_NOTEBOOK_ROOT:-__CORE_ROOT__}"
AGENT_TOOLS_ROOT="${AGENT_TOOLS_ROOT:-${AGENT_NOTEBOOK_ROOT:-$HOME/.local/share/agent-notebook}}"
export AGENT_NOTEBOOK_ROOT
export AGENT_TOOLS_ROOT

# shellcheck source=/dev/null
source "$AGENT_TOOLS_ROOT/lib/resolve_state_root.sh"
STATE_ROOT="$(resolve_state_root "$PROJECT_DIR")"

UPDATE_SCRIPT="$STATE_ROOT/scripts/update_project_memory.sh"

[ -x "$UPDATE_SCRIPT" ] || {
    echo "Error: project memory update script not found or not executable: $UPDATE_SCRIPT" >&2
    exit 1
}

exec "$UPDATE_SCRIPT" \
  --project-dir "$PROJECT_DIR" \
  --driver "$DRIVER" \
  --timeout-seconds "$TIMEOUT_SECONDS"
