#!/usr/bin/env bash
# Driver: qodercli
# Invokes qodercli as a non-interactive sub-agent.
#
# AT_* contract:
#   AT_PROMPT       (required) - prompt text
#   AT_OUTPUT       (required) - output file path
#   AT_RUN_LOG      (required) - run log file path
#   AT_TIMEOUT      (required) - timeout in seconds
#   AT_PROJECT_DIR  (required) - project directory
#   AT_MODEL        (optional) - model override
#   AT_ALLOW_TOOLS  (optional) - allowed tools spec
#
# Exit codes: 0=success, 124=timeout, other=failure
#
# Security: Uses --yolo because sub-agents cannot do interactive approval.

set -euo pipefail

TIMEOUT_BIN="$(command -v timeout || command -v gtimeout || true)"
[ -n "$TIMEOUT_BIN" ] || {
    echo "Error: neither timeout nor gtimeout is available" >&2
    exit 1
}

command -v qodercli >/dev/null 2>&1 || {
    echo "Error: qodercli is not installed or not in PATH" >&2
    exit 1
}

MODEL_ARGS=()
if [ -n "${AT_MODEL:-}" ]; then
    MODEL_ARGS=(--model "$AT_MODEL")
fi

TOOLS_ARGS=()
if [ -n "${AT_ALLOW_TOOLS:-}" ]; then
    TOOLS_ARGS=(--allowed-tools "$AT_ALLOW_TOOLS")
else
    TOOLS_ARGS=(--allowed-tools Bash)
fi

"$TIMEOUT_BIN" "$AT_TIMEOUT" qodercli \
    -w "$AT_PROJECT_DIR" \
    -p "$AT_PROMPT" \
    --yolo \
    ${TOOLS_ARGS[@]+"${TOOLS_ARGS[@]}"} \
    ${MODEL_ARGS[@]+"${MODEL_ARGS[@]}"} \
    -q \
    >"$AT_OUTPUT" \
    2>>"$AT_RUN_LOG"
