#!/usr/bin/env bash
# Shared agent invocation library for agent-tools v2.
# Provides:
#   run_agent()         — universal driver caller (used by all skills)
#   parse_agent_spec()  — parse "driver[:model]" syntax (agent-discuss only)

set -euo pipefail

# run_agent --driver NAME --project-dir DIR --prompt TEXT --output FILE
#           --run-log FILE --timeout SECONDS [--model MODEL] [--allow-tools TOOLS]
#
# Sets AT_* env vars, calls drivers/${driver}.sh, returns its exit code.
run_agent() {
    local driver="" project_dir="" prompt="" output="" run_log="" timeout_s="" model="" allow_tools=""

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --driver)      driver="$2";      shift 2 ;;
            --project-dir) project_dir="$2"; shift 2 ;;
            --prompt)      prompt="$2";      shift 2 ;;
            --output)      output="$2";      shift 2 ;;
            --run-log)     run_log="$2";     shift 2 ;;
            --timeout)     timeout_s="$2";   shift 2 ;;
            --model)       model="$2";       shift 2 ;;
            --allow-tools) allow_tools="$2"; shift 2 ;;
            *) echo "run_agent: unknown option: $1" >&2; return 1 ;;
        esac
    done

    [ -n "$driver" ] || { echo "run_agent: --driver is required" >&2; return 1; }
    [ -n "$prompt" ] || { echo "run_agent: --prompt is required" >&2; return 1; }
    [ -n "$output" ] || { echo "run_agent: --output is required" >&2; return 1; }
    [ -n "$run_log" ] || { echo "run_agent: --run-log is required" >&2; return 1; }
    [ -n "$timeout_s" ] || { echo "run_agent: --timeout is required" >&2; return 1; }

    # Resolve AGENT_TOOLS_ROOT to find drivers
    local at_root="${AGENT_TOOLS_ROOT:-$HOME/.local/share/agent-tools}"
    local driver_script="$at_root/drivers/${driver}.sh"

    [ -f "$driver_script" ] || {
        echo "run_agent: driver not found: $driver_script" >&2
        return 1
    }
    [ -x "$driver_script" ] || {
        echo "run_agent: driver not executable: $driver_script" >&2
        return 1
    }

    # Export AT_* contract
    export AT_PROMPT="$prompt"
    export AT_OUTPUT="$output"
    export AT_RUN_LOG="$run_log"
    export AT_TIMEOUT="$timeout_s"
    export AT_PROJECT_DIR="${project_dir:-$(pwd)}"
    export AT_MODEL="${model:-}"
    export AT_ALLOW_TOOLS="${allow_tools:-}"

    mkdir -p "$(dirname "$output")" "$(dirname "$run_log")"
    {
        printf '[agent-notebook] started_at=%s\n' "$(date -Iseconds)"
        printf '[agent-notebook] driver=%s\n' "$driver"
        printf '[agent-notebook] project_dir=%s\n' "$AT_PROJECT_DIR"
        printf '[agent-notebook] output=%s\n' "$AT_OUTPUT"
        printf '[agent-notebook] timeout=%s\n' "$AT_TIMEOUT"
        if [ -n "$AT_MODEL" ]; then
            printf '[agent-notebook] model=%s\n' "$AT_MODEL"
        fi
        printf '\n'
    } >"$run_log"

    local status=0
    if "$driver_script"; then
        status=0
    else
        status=$?
    fi

    {
        printf '\n[agent-notebook] finished_at=%s\n' "$(date -Iseconds)"
        printf '[agent-notebook] exit_code=%s\n' "$status"
    } >>"$run_log"

    return "$status"
}

# parse_agent_spec SPEC
#
# Parses "driver[:model]" into three variables printed on stdout:
#   driver model label
#
# Examples:
#   claude:sonnet   -> claude sonnet claude_sonnet
#   qodercli        -> qodercli "" qodercli
#   codex:gpt-5     -> codex gpt-5 codex_gpt-5
sanitize_agent_label_component() {
    local raw="$1"
    local sanitized
    sanitized="$(printf '%s' "$raw" | tr '[:space:]/:' '___' | tr -cd '[:alnum:]_.-')"
    [ -n "$sanitized" ] || sanitized="agent"
    printf '%s' "$sanitized"
}

parse_agent_spec() {
    local spec="$1"
    local driver model label safe_driver safe_model

    if [[ "$spec" == *:* ]]; then
        driver="${spec%%:*}"
        model="${spec#*:}"
    else
        driver="$spec"
        model=""
    fi

    [ -n "$driver" ] || {
        echo "parse_agent_spec: empty driver in spec: $spec" >&2
        return 1
    }

    safe_driver="$(sanitize_agent_label_component "$driver")"
    if [ -n "$model" ]; then
        safe_model="$(sanitize_agent_label_component "$model")"
        label="${safe_driver}_${safe_model}"
    else
        label="$safe_driver"
    fi

    printf '%s|%s|%s\n' "$driver" "$model" "$label"
}
