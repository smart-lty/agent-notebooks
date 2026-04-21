#!/usr/bin/env bash
# Unified session source resolution for agent-tools v2.
# Loads source adapters from sources/*.sh as plugins.

set -euo pipefail

# detect_stat_impl
# Returns "gnu" or "bsd" depending on the platform.
detect_stat_impl() {
    if stat -c '%Y' "$0" >/dev/null 2>&1; then
        echo "gnu"
    else
        echo "bsd"
    fi
}

# print_mtime_and_path STAT_IMPL PATH
print_mtime_and_path() {
    local stat_impl="$1"
    local path="$2"

    if [ "$stat_impl" = "gnu" ]; then
        stat -c '%Y	%n' "$path"
    else
        stat -f '%m	%N' "$path"
    fi
}

# latest_file_by_mtime STAT_IMPL SEARCH_DIR
latest_file_by_mtime() {
    local stat_impl="$1"
    local search_dir="$2"

    [ -d "$search_dir" ] || return 0

    find "$search_dir" -type f -name '*.jsonl' 2>/dev/null | while IFS= read -r file; do
        print_mtime_and_path "$stat_impl" "$file"
    done | sort -rn | head -1 | cut -f2-
}

# default_live_source
#
# Picks the safest default live session source for the current host agent.
default_live_source() {
    if [ -n "${CODEX_THREAD_ID:-}" ]; then
        printf '%s\n' "current-codex"
    else
        printf '%s\n' "current-claude"
    fi
}

# resolve_source SOURCE SOURCE_FILE STAT_IMPL
#
# Dispatches to the appropriate source adapter.
# For "file" source, returns the explicit file path.
# For source adapters (e.g., "current-claude"), loads the adapter script
# and calls resolve_current_session().
resolve_source() {
    local source="$1"
    local explicit_file="$2"
    local stat_impl="$3"

    if [ "$source" = "file" ]; then
        printf '%s\n' "$explicit_file"
        return 0
    fi

    local at_root="${AGENT_TOOLS_ROOT:-$HOME/.local/share/agent-tools}"
    local source_script="$at_root/sources/${source}.sh"

    [ -f "$source_script" ] || {
        echo "resolve_source: source adapter not found: $source_script" >&2
        return 1
    }

    # Source the adapter, which defines resolve_current_session()
    # shellcheck source=/dev/null
    source "$source_script"

    resolve_current_session "$stat_impl"
}

# infer_source_type SOURCE EXPLICIT_TYPE SESSION_FILE
infer_source_type() {
    local source="$1"
    local explicit_type="$2"
    local session_file="$3"

    if [ "$explicit_type" != "auto" ]; then
        printf '%s\n' "$explicit_type"
        return 0
    fi

    local at_root="${AGENT_TOOLS_ROOT:-$HOME/.local/share/agent-tools}"
    local source_script="$at_root/sources/${source}.sh"

    if [ -f "$source_script" ]; then
        # shellcheck source=/dev/null
        source "$source_script"
        if declare -f session_type_id >/dev/null 2>&1; then
            session_type_id
            return 0
        fi
    fi

    # Fallback heuristics
    case "$source" in
        current-claude) printf '%s\n' "claude" ;;
        current-codex)  printf '%s\n' "codex" ;;
        *)
            if printf '%s' "$session_file" | grep -q '/\.codex/'; then
                printf '%s\n' "codex"
            else
                printf '%s\n' "claude"
            fi
            ;;
    esac
}

# source_type_label TYPE
source_type_label() {
    case "$1" in
        claude) printf '%s\n' "Claude Code" ;;
        codex)  printf '%s\n' "Codex" ;;
        gemini) printf '%s\n' "Gemini CLI" ;;
        *)      printf '%s\n' "$1" ;;
    esac
}
