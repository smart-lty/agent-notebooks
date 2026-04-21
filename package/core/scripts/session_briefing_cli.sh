#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
AGENT_TOOLS_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
export AGENT_TOOLS_ROOT

# shellcheck source=/dev/null
source "$AGENT_TOOLS_ROOT/lib/resolve_source.sh"
# shellcheck source=/dev/null
source "$AGENT_TOOLS_ROOT/lib/resolve_state_root.sh"
# shellcheck source=/dev/null
source "$AGENT_TOOLS_ROOT/lib/run_agent.sh"

usage() {
    cat <<'EOF'
Usage:
  session-briefing [options]

Source selection:
  --source current-claude|current-codex|file
  --source-file /path/to/session.jsonl
  --source-type auto|claude|codex|gemini
  Default source: current-codex when CODEX_THREAD_ID is present, else current-claude

Driver/model:
  --driver qodercli|codex|claude        (v1 alias: --backend)
  --model MODEL
  --list-drivers

Output:
  --project /path/to/project
  --state-root .anotes|.tmp
  --topic "brief topic"
  --output /path/to/briefing.md
  --timeout-seconds N
  --keep-meta
  --keep-run-log

Compatibility aliases:
  --file /path/to/session.jsonl    == --source file --source-file PATH
  --codex                          == --source current-codex
  --backend NAME                   == --driver NAME

Examples:
  session-briefing --source current-codex --driver qodercli --project "$PWD"
  session-briefing --source-file /tmp/session.jsonl --source-type codex --driver codex --output /tmp/briefing.md
  session-briefing --driver claude --model kimi-k2.5 --project "$PWD"
EOF
}

slugify() {
    printf '%s' "$1" | tr '[:space:]/' '__' | tr -cd '[:alnum:]_-' | head -c 30
}

render_prompt() {
    local template="$1"
    local session_file="$2"
    local agent_type="$3"
    local driver="$4"
    local project_dir="$5"
    local output_path="$6"
    local generated_at="$7"
    local content

    content=$(cat "$template")
    content="${content//__SESSION_FILE__/$session_file}"
    content="${content//__AGENT_TYPE__/$agent_type}"
    content="${content//__BACKEND__/$driver}"
    content="${content//__PROJECT_DIR__/$project_dir}"
    content="${content//__OUTPUT_PATH__/$output_path}"
    content="${content//__GENERATED_AT__/$generated_at}"
    printf '%s' "$content"
}

write_meta_json() {
    local meta_path="$1"
    local source="$2"
    local source_type="$3"
    local session_file="$4"
    local driver="$5"
    local project_dir="$6"
    local output_path="$7"
    local run_log="$8"

    python3 - <<'PY' "$meta_path" "$source" "$source_type" "$session_file" "$driver" "$project_dir" "$output_path" "$run_log"
import json
import sys
from datetime import datetime, timezone

meta_path, source, source_type, session_file, driver, project_dir, output_path, run_log = sys.argv[1:]
payload = {
    "source": source,
    "source_type": source_type,
    "session_file": session_file,
    "driver": driver,
    "project_root": project_dir,
    "output_path": output_path,
    "run_log": run_log,
    "generated_at": datetime.now(timezone.utc).isoformat(),
}
with open(meta_path, "w", encoding="utf-8") as f:
    json.dump(payload, f, ensure_ascii=True, indent=2)
    f.write("\n")
PY
}

SOURCE="$(default_live_source)"
SOURCE_FILE=""
SOURCE_TYPE="auto"
PROJECT_DIR="$(pwd)"
DRIVER="qodercli"
MODEL=""
OUTPUT_PATH=""
TOPIC=""
TIMEOUT_SECONDS="600"
STATE_ROOT_ARG=""
LIST_DRIVERS=0
KEEP_META=0
KEEP_RUN_LOG=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --source) SOURCE="$2"; shift 2 ;;
        --source-file) SOURCE_FILE="$2"; shift 2 ;;
        --source-type) SOURCE_TYPE="$2"; shift 2 ;;
        --file) SOURCE="file"; SOURCE_FILE="$2"; shift 2 ;;
        --codex) SOURCE="current-codex"; shift ;;
        --driver|--backend) DRIVER="$2"; shift 2 ;;
        --model) MODEL="$2"; shift 2 ;;
        --list-drivers|--list-backends)
            LIST_DRIVERS=1; shift ;;
        --project) PROJECT_DIR="$2"; shift 2 ;;
        --state-root) STATE_ROOT_ARG="$2"; shift 2 ;;
        --topic) TOPIC="$2"; shift 2 ;;
        --output) OUTPUT_PATH="$2"; shift 2 ;;
        --timeout-seconds) TIMEOUT_SECONDS="$2"; shift 2 ;;
        --keep-meta) KEEP_META=1; shift ;;
        --keep-run-log) KEEP_RUN_LOG=1; shift ;;
        -h|--help) usage; exit 0 ;;
        *) echo "Unknown option: $1" >&2; usage >&2; exit 1 ;;
    esac
done

if [ -n "$SOURCE_FILE" ] && [ "$SOURCE" = "current-claude" ]; then
    SOURCE="file"
fi

if [ "$LIST_DRIVERS" -eq 1 ]; then
    # List available drivers (plugin discovery, no hardcoded case)
    find "$AGENT_TOOLS_ROOT/drivers" -maxdepth 1 -type f -name '*.sh' 2>/dev/null \
        | sed 's|.*/||; s/\.sh$//' | sort
    exit 0
fi

# Validate source
case "$SOURCE" in
    file) ;;
    *)
        [ -f "$AGENT_TOOLS_ROOT/sources/${SOURCE}.sh" ] || {
            echo "Error: unsupported source: $SOURCE (no adapter at sources/${SOURCE}.sh)" >&2
            exit 1
        }
        ;;
esac

case "$SOURCE_TYPE" in
    auto|claude|codex|gemini) ;;
    *) echo "Error: unsupported source type: $SOURCE_TYPE" >&2; exit 1 ;;
esac

case "$TIMEOUT_SECONDS" in
    ''|*[!0-9]*)
        echo "Error: --timeout-seconds must be a positive integer" >&2
        exit 1
        ;;
esac

if [ "$SOURCE" = "file" ] && [ -z "$SOURCE_FILE" ]; then
    echo "Error: --source file requires --source-file" >&2
    exit 1
fi

# Validate driver exists
[ -f "$AGENT_TOOLS_ROOT/drivers/${DRIVER}.sh" ] || {
    echo "Error: unsupported driver: $DRIVER (no script at drivers/${DRIVER}.sh)" >&2
    exit 1
}

# Resolve session source
STAT_IMPL="$(detect_stat_impl)"
SESSION_FILE="$(resolve_source "$SOURCE" "$SOURCE_FILE" "$STAT_IMPL")"

if [ -z "$SESSION_FILE" ] || [ ! -f "$SESSION_FILE" ]; then
    echo "Error: session file not found: $SESSION_FILE" >&2
    exit 1
fi

RESOLVED_SOURCE_TYPE="$(infer_source_type "$SOURCE" "$SOURCE_TYPE" "$SESSION_FILE")"
AGENT_TYPE_LABEL="$(source_type_label "$RESOLVED_SOURCE_TYPE")"

# Resolve output path
if [ -z "$OUTPUT_PATH" ]; then
    STATE_ROOT="$(resolve_state_root "$PROJECT_DIR" "$STATE_ROOT_ARG")"
    BRIEFINGS_DIR="$STATE_ROOT/artifacts/session-briefings"
    TIMESTAMP=$(date +%Y%m%d_%H%M%S)
    if [ -n "$TOPIC" ]; then
        TOPIC_SLUG="$(slugify "$TOPIC")"
        BRIEFING_ID="${TIMESTAMP}_${TOPIC_SLUG}"
    else
        BRIEFING_ID="$TIMESTAMP"
    fi
    OUTPUT_DIR="$BRIEFINGS_DIR/$BRIEFING_ID"
    mkdir -p "$OUTPUT_DIR"
    OUTPUT_PATH="$OUTPUT_DIR/briefing.md"
else
    OUTPUT_DIR="$(dirname "$OUTPUT_PATH")"
    mkdir -p "$OUTPUT_DIR"
fi

TMP_OUTPUT="$(mktemp "$OUTPUT_DIR/.briefing.XXXXXX")"
OUTPUT_BASENAME="$(basename "$OUTPUT_PATH")"
OUTPUT_STEM="${OUTPUT_BASENAME%.*}"
RUN_LOG="$OUTPUT_DIR/${OUTPUT_STEM}.${DRIVER}.run.log"
META_PATH="$OUTPUT_DIR/${OUTPUT_STEM}.meta.json"
PROMPT_TEMPLATE="$AGENT_TOOLS_ROOT/prompts/session-briefing/briefing_prompt.md"
GENERATED_AT="$(date -Iseconds)"
PROMPT="$(render_prompt "$PROMPT_TEMPLATE" "$SESSION_FILE" "$AGENT_TYPE_LABEL" "$DRIVER" "$PROJECT_DIR" "$OUTPUT_PATH" "$GENERATED_AT")"

cleanup() {
    rm -f "$TMP_OUTPUT"
}
trap cleanup EXIT

echo "Source:   $SOURCE" >&2
echo "Session:  $SESSION_FILE" >&2
echo "Agent:    $AGENT_TYPE_LABEL" >&2
echo "Driver:   $DRIVER" >&2
[ -z "$MODEL" ] || echo "Model:    $MODEL" >&2
echo "Output:   $OUTPUT_PATH" >&2
echo "Run log:  $RUN_LOG" >&2
echo "Meta:     $META_PATH" >&2
echo "Timeout:  ${TIMEOUT_SECONDS}s" >&2
echo "Running $DRIVER..." >&2

# Use shared run_agent() instead of inline backend call
DRIVER_EXIT=0
if run_agent \
    --driver "$DRIVER" \
    --project-dir "$PROJECT_DIR" \
    --prompt "$PROMPT" \
    --output "$TMP_OUTPUT" \
    --run-log "$RUN_LOG" \
    --timeout "$TIMEOUT_SECONDS" \
    --model "$MODEL"; then
    :
else
    DRIVER_EXIT=$?
    if [ "$DRIVER_EXIT" -eq 124 ]; then
        echo "Error: driver timed out after ${TIMEOUT_SECONDS}s (see $RUN_LOG)" >&2
    else
        echo "Error: driver failed with exit code $DRIVER_EXIT (see $RUN_LOG)" >&2
    fi
    exit "$DRIVER_EXIT"
fi

if [ -s "$OUTPUT_PATH" ]; then
    :
elif [ -s "$TMP_OUTPUT" ]; then
    mv "$TMP_OUTPUT" "$OUTPUT_PATH"
else
    echo "Warning: briefing file was not created at $OUTPUT_PATH (see $RUN_LOG)" >&2
    exit 1
fi

if [ "$KEEP_META" -eq 1 ]; then
    write_meta_json "$META_PATH" "$SOURCE" "$RESOLVED_SOURCE_TYPE" "$SESSION_FILE" "$DRIVER" "$PROJECT_DIR" "$OUTPUT_PATH" "$RUN_LOG"
else
    rm -f "$META_PATH"
fi

if [ "$KEEP_RUN_LOG" -eq 1 ]; then
    :
elif [ -s "$RUN_LOG" ]; then
    :
else
    rm -f "$RUN_LOG"
fi

echo "Briefing generated: $OUTPUT_PATH" >&2
if [ "$KEEP_RUN_LOG" -eq 1 ] || [ -s "$RUN_LOG" ]; then
    echo "Run log saved: $RUN_LOG" >&2
fi
if [ "$KEEP_META" -eq 1 ]; then
    echo "Metadata saved: $META_PATH" >&2
fi
printf '%s\n' "$OUTPUT_PATH"
