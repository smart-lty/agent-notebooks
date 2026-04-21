#!/usr/bin/env bash
# Driver: codex
# Invokes the Codex CLI as a non-interactive sub-agent.
#
# AT_* contract:
#   AT_PROMPT       (required) - prompt text
#   AT_OUTPUT       (required) - output file path
#   AT_RUN_LOG      (required) - run log file path
#   AT_TIMEOUT      (required) - timeout in seconds
#   AT_PROJECT_DIR  (required) - project directory
#   AT_MODEL        (optional) - model override
#   AT_ALLOW_TOOLS  (optional) - unused
#
# Exit codes: 0=success, 124=timeout, other=failure
#
# Security: Uses --dangerously-bypass-approvals-and-sandbox because
# sub-agents cannot do interactive approval.

set -euo pipefail

TIMEOUT_BIN="$(command -v timeout || command -v gtimeout || true)"
[ -n "$TIMEOUT_BIN" ] || {
    echo "Error: neither timeout nor gtimeout is available" >&2
    exit 1
}

command -v codex >/dev/null 2>&1 || {
    echo "Error: codex is not installed or not in PATH" >&2
    exit 1
}

MODEL_ARGS=()
if [ -n "${AT_MODEL:-}" ]; then
    MODEL_ARGS=(--model "$AT_MODEL")
fi

INSTRUCTION_ARGS=(
    -c 'developer_instructions="You are running inside agent-notebook codex driver. Never use skills. Never read any SKILL.md file. Never invoke session-briefing, agent-discuss, project-memory, or agent-notebook. Read the explicitly provided paths directly and write the requested output path. Use shell commands only when strictly needed to inspect those explicit paths."'
    -c 'model_reasoning_effort="medium"'
)

"$TIMEOUT_BIN" "$AT_TIMEOUT" bash -lc 'printf "%s" "$1" | codex exec \
    --ephemeral \
    --dangerously-bypass-approvals-and-sandbox \
    --skip-git-repo-check \
    --color never \
    -C "$2" \
    -o "$3" \
    "${@:5}" \
    - >> "$4" 2>&1' _ \
    "$AT_PROMPT" \
    "$AT_PROJECT_DIR" \
    "$AT_OUTPUT" \
    "$AT_RUN_LOG" \
    ${INSTRUCTION_ARGS[@]+"${INSTRUCTION_ARGS[@]}"} \
    ${MODEL_ARGS[@]+"${MODEL_ARGS[@]}"}
