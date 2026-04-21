#!/usr/bin/env bash
# Source adapter: current-codex
# Resolves the current Codex CLI session file.

# resolve_current_session STAT_IMPL
# Prints absolute path to the most recent Codex session JSONL file.
resolve_current_session() {
    local stat_impl="${1:-gnu}"
    local thread_id="${CODEX_THREAD_ID:-}"
    local current_session=""

    if [ -n "$thread_id" ]; then
        current_session=$(find "$HOME/.codex/sessions" -type f -name "rollout-*-${thread_id}.jsonl" 2>/dev/null | head -1)
        if [ -n "$current_session" ]; then
            printf '%s\n' "$current_session"
            return 0
        fi
    fi

    # Fallback: latest by mtime
    # latest_file_by_mtime is provided by resolve_source.sh (already sourced)
    latest_file_by_mtime "$stat_impl" "$HOME/.codex/sessions"
}

# session_type_id
session_type_id() {
    printf '%s\n' "codex"
}

# session_type_label
session_type_label() {
    printf '%s\n' "Codex"
}
