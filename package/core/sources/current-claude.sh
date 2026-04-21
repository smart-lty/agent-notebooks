#!/usr/bin/env bash
# Source adapter: current-claude
# Resolves the current Claude Code session file.

# resolve_current_session [STAT_IMPL]
# Prints absolute path to the most recent Claude session JSONL file.
resolve_current_session() {
    local sid
    sid=$(tail -1 "$HOME/.claude/history.jsonl" | python3 -c "import json,sys; print(json.loads(sys.stdin.readline())['sessionId'])")
    find "$HOME/.claude/projects" -name "${sid}.jsonl" -type f 2>/dev/null | head -1
}

# session_type_id
# Returns the machine-readable type ID.
session_type_id() {
    printf '%s\n' "claude"
}

# session_type_label
# Returns the human-readable label.
session_type_label() {
    printf '%s\n' "Claude Code"
}
