#!/usr/bin/env bash
# STATE_ROOT resolution per DESIGN.md Section 6.
#
# Priority:
#   1. Explicit --state-root argument
#   2. AGENT_TOOLS_STATE_ROOT env var
#   3. <project>/.anotes exists -> .anotes
#   4. <project>/.tmp exists -> .tmp
#   5. Default -> .anotes

set -euo pipefail

# resolve_state_root PROJECT_DIR [EXPLICIT_STATE_ROOT]
#
# Prints the absolute path to the resolved state root.
resolve_state_root() {
    local project_dir="$1"
    local explicit="${2:-}"

    # 1. Explicit argument
    if [ -n "$explicit" ]; then
        printf '%s\n' "$project_dir/$explicit"
        return 0
    fi

    # 2. Environment variable
    if [ -n "${AGENT_TOOLS_STATE_ROOT:-}" ]; then
        printf '%s\n' "$project_dir/$AGENT_TOOLS_STATE_ROOT"
        return 0
    fi

    # 3. .anotes exists
    if [ -d "$project_dir/.anotes" ]; then
        printf '%s\n' "$project_dir/.anotes"
        return 0
    fi

    # 4. Existing .tmp workflow
    if [ -d "$project_dir/.tmp" ]; then
        printf '%s\n' "$project_dir/.tmp"
        return 0
    fi

    # 5. Default
    printf '%s\n' "$project_dir/.anotes"
}

# state_root_basename STATE_ROOT_PATH
#
# Returns the basename of the state root (e.g., ".anotes" or ".tmp").
state_root_basename() {
    basename "$1"
}
