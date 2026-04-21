#!/usr/bin/env bash
# Driver: claude
# Invokes the Claude Code CLI as a non-interactive sub-agent.
#
# AT_* contract:
#   AT_PROMPT       (required) - prompt text
#   AT_OUTPUT       (required) - output file path
#   AT_RUN_LOG      (required) - run log file path
#   AT_TIMEOUT      (required) - timeout in seconds
#   AT_PROJECT_DIR  (required) - project directory
#   AT_MODEL        (optional) - model override
#   AT_ALLOW_TOOLS  (optional) - allowed tools (unused by claude driver)
#
# Exit codes: 0=success, 124=timeout, other=failure
#
# Security: Uses --dangerously-skip-permissions because sub-agents
# cannot do interactive approval.

set -euo pipefail

TIMEOUT_BIN="$(command -v timeout || command -v gtimeout || true)"
[ -n "$TIMEOUT_BIN" ] || {
    echo "Error: neither timeout nor gtimeout is available" >&2
    exit 1
}

command -v claude >/dev/null 2>&1 || {
    echo "Error: claude is not installed or not in PATH" >&2
    exit 1
}

MODEL_ARGS=()
if [ -n "${AT_MODEL:-}" ]; then
    MODEL_ARGS=(--model "$AT_MODEL")
fi

"$TIMEOUT_BIN" "$AT_TIMEOUT" bash -lc '
    cd "$1"
    printf "%s" "$2" | claude \
        --print \
        --output-format text \
        --no-session-persistence \
        --dangerously-skip-permissions \
        "${@:5}" \
        --add-dir "$1" \
        > "$3" 2>> "$4"
' _ \
    "$AT_PROJECT_DIR" \
    "$AT_PROMPT" \
    "$AT_OUTPUT" \
    "$AT_RUN_LOG" \
    ${MODEL_ARGS[@]+"${MODEL_ARGS[@]}"}
