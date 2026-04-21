#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
AGENT_TOOLS_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
export AGENT_TOOLS_ROOT

EXTRACT_VERDICTS="$SCRIPT_DIR/extract_verdicts.sh"
SESSION_BRIEFING_CLI="$SCRIPT_DIR/session_briefing_cli.sh"

# shellcheck source=/dev/null
source "$AGENT_TOOLS_ROOT/lib/resolve_source.sh"
# shellcheck source=/dev/null
source "$AGENT_TOOLS_ROOT/lib/resolve_state_root.sh"
# shellcheck source=/dev/null
source "$AGENT_TOOLS_ROOT/lib/run_agent.sh"

usage() {
    cat <<'EOF'
Usage:
  agent-discuss [options]

Required topic input:
  --topic "discussion question"
  --topic-file /path/to/topic.md

Optional context:
  --file /abs/path/to/file          # may be repeated
  --project /path/to/project
  --state-root .anotes|.tmp

Session briefing input:
  --source current-claude|current-codex|file|none
  --source-file /path/to/session.jsonl
  --source-type auto|claude|codex|gemini
  --briefing-driver qodercli|codex|claude  (v1 alias: --briefing-backend)
  Default source: current-codex when CODEX_THREAD_ID is present, else current-claude

Discussants:
  --participants auto|driver[:model],driver[:model],...
  --timeout-seconds N
  --list-drivers

Output:
  --output-dir /path/to/discussion-dir
  --keep-run-log

Examples:
  agent-discuss --project "$PWD" --topic "这个 patch 的风险在哪里" --file /abs/path/a.py --source current-claude
  agent-discuss --topic-file /tmp/topic.md --source current-codex --briefing-driver codex --participants claude:sonnet,qodercli,codex:gpt-5
  agent-discuss --source none --topic "review this design" --topic-file /tmp/topic.md --file /abs/path/design.md
EOF
}

default_project_dir() {
    if git rev-parse --show-toplevel >/dev/null 2>&1; then
        git rev-parse --show-toplevel
    else
        pwd
    fi
}

slugify() {
    printf '%s' "$1" | tr '[:space:]/' '__' | tr -cd '[:alnum:]_-' | head -c 30
}

join_by_comma() {
    local first=1
    local item
    for item in "$@"; do
        if [ "$first" -eq 1 ]; then
            printf '%s' "$item"
            first=0
        else
            printf ',%s' "$item"
        fi
    done
}

render_discussant_prompt() {
    local template="$1"
    local topic_path="$2"
    local briefing_path="$3"
    local project_memory_path="$4"
    local output_path="$5"
    local content

    content="$(cat "$template")"
    content="${content//__TOPIC_PATH__/$topic_path}"
    content="${content//__BRIEFING_PATH__/$briefing_path}"
    content="${content//__PROJECT_MEMORY_PATH__/$project_memory_path}"
    content="${content//__OUTPUT_PATH__/$output_path}"
    printf '%s' "$content"
}

write_topic_file() {
    local output_path="$1"
    local topic_text="$2"
    shift 2
    # Fix v1 bug: safe empty array expansion under set -u
    local files=()
    if [ $# -gt 0 ]; then
        files=("$@")
    fi

    {
        printf '# Discussion Topic\n\n'
        printf '%s\n\n' "$topic_text"
        printf '## Related Files\n\n'
        if [ "${#files[@]}" -eq 0 ]; then
            printf -- '- [none specified]\n'
        else
            local f
            for f in "${files[@]}"; do
                printf -- '- `%s`\n' "$f"
            done
        fi
    } >"$output_path"
}

# discover_available_drivers
# Lists driver names from the drivers/ directory (plugin-based, no hardcoded case)
discover_available_drivers() {
    find "$AGENT_TOOLS_ROOT/drivers" -maxdepth 1 -type f -name '*.sh' 2>/dev/null \
        | sed 's|.*/||; s/\.sh$//' | sort
}

# discover_installed_drivers
# Lists drivers whose CLI is also in PATH
discover_installed_drivers() {
    local driver
    while IFS= read -r driver; do
        [ -n "$driver" ] || continue
        if command -v "$driver" >/dev/null 2>&1; then
            printf '%s\n' "$driver"
        fi
    done < <(discover_available_drivers)
}

# resolve_participants PARTICIPANTS_RAW
# Supports "auto" and comma-separated "driver[:model]" specs.
# Outputs one "driver\tmodel\tlabel" per line.
resolve_participants() {
    local participants_raw="$1"

    if [ "$participants_raw" = "auto" ]; then
        # Auto-detect installed drivers (no model)
        local driver
        while IFS= read -r driver; do
            [ -n "$driver" ] || continue
            printf '%s||%s\n' "$driver" "$driver"
        done < <(discover_installed_drivers)
    else
        # Parse each spec via parse_agent_spec
        IFS=',' read -r -a specs <<<"$participants_raw"
        local spec
        for spec in "${specs[@]}"; do
            [ -n "$spec" ] || continue
            parse_agent_spec "$spec"
        done
    fi
}

validate_participants() {
    local line driver model label
    while IFS='|' read -r driver model label; do
        [ -n "$driver" ] || continue
        [ -f "$AGENT_TOOLS_ROOT/drivers/${driver}.sh" ] || {
            echo "Error: unsupported discussant driver: $driver" >&2
            return 1
        }
    done
}

PROJECT_DIR="$(default_project_dir)"
TOPIC=""
TOPIC_FILE=""
SOURCE="$(default_live_source)"
SOURCE_FILE=""
SOURCE_TYPE="auto"
BRIEFING_DRIVER="qodercli"
PARTICIPANTS="auto"
OUTPUT_DIR=""
TIMEOUT_SECONDS="600"
STATE_ROOT_ARG=""
KEEP_RUN_LOG=0
LIST_DRIVERS=0
FILES=()

while [[ $# -gt 0 ]]; do
    case "$1" in
        --project) PROJECT_DIR="$2"; shift 2 ;;
        --state-root) STATE_ROOT_ARG="$2"; shift 2 ;;
        --topic) TOPIC="$2"; shift 2 ;;
        --topic-file) TOPIC_FILE="$2"; shift 2 ;;
        --file) FILES+=("$2"); shift 2 ;;
        --source) SOURCE="$2"; shift 2 ;;
        --source-file) SOURCE_FILE="$2"; shift 2 ;;
        --source-type) SOURCE_TYPE="$2"; shift 2 ;;
        --briefing-driver|--briefing-backend) BRIEFING_DRIVER="$2"; shift 2 ;;
        --participants) PARTICIPANTS="$2"; shift 2 ;;
        --output-dir) OUTPUT_DIR="$2"; shift 2 ;;
        --timeout-seconds) TIMEOUT_SECONDS="$2"; shift 2 ;;
        --keep-run-log) KEEP_RUN_LOG=1; shift ;;
        --list-drivers|--list-backends) LIST_DRIVERS=1; shift ;;
        -h|--help) usage; exit 0 ;;
        *) echo "Unknown option: $1" >&2; usage >&2; exit 1 ;;
    esac
done

if [ "$LIST_DRIVERS" -eq 1 ]; then
    discover_available_drivers
    exit 0
fi

# Validate source
case "$SOURCE" in
    none) ;; # Explicit no-briefing mode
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

[ -d "$PROJECT_DIR" ] || {
    echo "Error: project directory not found: $PROJECT_DIR" >&2
    exit 1
}

if [ -n "$TOPIC" ] && [ -n "$TOPIC_FILE" ]; then
    echo "Error: use either --topic or --topic-file, not both" >&2
    exit 1
fi

if [ -z "$TOPIC" ] && [ -z "$TOPIC_FILE" ]; then
    echo "Error: one of --topic or --topic-file is required" >&2
    exit 1
fi

if [ -n "$TOPIC_FILE" ] && [ ! -f "$TOPIC_FILE" ]; then
    echo "Error: topic file not found: $TOPIC_FILE" >&2
    exit 1
fi

if [ "$SOURCE" = "file" ] && [ -z "$SOURCE_FILE" ]; then
    echo "Error: --source file requires --source-file" >&2
    exit 1
fi

# Validate briefing driver (only needed when source != none)
if [ "$SOURCE" != "none" ]; then
    [ -f "$AGENT_TOOLS_ROOT/drivers/${BRIEFING_DRIVER}.sh" ] || {
        echo "Error: unsupported briefing driver: $BRIEFING_DRIVER" >&2
        exit 1
    }
fi

# Resolve participants -> array of "driver\tmodel\tlabel"
mapfile -t RESOLVED_LINES < <(resolve_participants "$PARTICIPANTS")
[ "${#RESOLVED_LINES[@]}" -gt 0 ] || {
    echo "Error: no participants resolved" >&2
    exit 1
}

# Validate all participant drivers exist
printf '%s\n' "${RESOLVED_LINES[@]}" | validate_participants

TOPIC_LABEL="$TOPIC"
if [ -z "$TOPIC_LABEL" ]; then
    TOPIC_LABEL="$(basename "$TOPIC_FILE" .md)"
fi

if [ -z "$OUTPUT_DIR" ]; then
    STATE_ROOT="$(resolve_state_root "$PROJECT_DIR" "$STATE_ROOT_ARG")"
    TIMESTAMP="$(date +%Y%m%d_%H%M%S)"
    TOPIC_SLUG="$(slugify "$TOPIC_LABEL")"
    [ -n "$TOPIC_SLUG" ] || TOPIC_SLUG="discussion"
    OUTPUT_DIR="$STATE_ROOT/artifacts/agent-discuss/${TIMESTAMP}_${TOPIC_SLUG}"
fi

mkdir -p "$OUTPUT_DIR/context" "$OUTPUT_DIR/opinions"

# Write topic file
TOPIC_PATH="$OUTPUT_DIR/topic.md"
if [ -n "$TOPIC_FILE" ]; then
    cp "$TOPIC_FILE" "$TOPIC_PATH"
else
    # Fix v1 bug: safe empty array expansion
    write_topic_file "$TOPIC_PATH" "$TOPIC" ${FILES[@]+"${FILES[@]}"}
fi

# Generate briefing (unless --source none)
BRIEFING_PATH="$OUTPUT_DIR/context/briefing.md"
if [ "$SOURCE" = "none" ]; then
    # No briefing in --source none mode
    BRIEFING_PATH="[not provided]"
else
    BRIEFING_SOURCE="$SOURCE"
    BRIEFING_SOURCE_FILE="$SOURCE_FILE"
    BRIEFING_SOURCE_TYPE="$SOURCE_TYPE"

    if [ "$SOURCE" != "file" ]; then
        STAT_IMPL="$(detect_stat_impl)"
        LIVE_SOURCE_FILE="$(resolve_source "$SOURCE" "$SOURCE_FILE" "$STAT_IMPL")"
        [ -n "$LIVE_SOURCE_FILE" ] && [ -f "$LIVE_SOURCE_FILE" ] || {
            echo "Error: failed to resolve live session source for snapshot: $SOURCE" >&2
            exit 1
        }
        SNAPSHOT_PATH="$OUTPUT_DIR/context/session_source_snapshot.jsonl"
        cp "$LIVE_SOURCE_FILE" "$SNAPSHOT_PATH"
        BRIEFING_SOURCE="file"
        BRIEFING_SOURCE_FILE="$SNAPSHOT_PATH"
        BRIEFING_SOURCE_TYPE="$(infer_source_type "$SOURCE" "$SOURCE_TYPE" "$LIVE_SOURCE_FILE")"
    fi

    SESSION_BRIEFING_ARGS=(
        --source "$BRIEFING_SOURCE"
        --source-type "$BRIEFING_SOURCE_TYPE"
        --driver "$BRIEFING_DRIVER"
        --project "$PROJECT_DIR"
        --topic "$TOPIC_LABEL"
        --output "$BRIEFING_PATH"
        --timeout-seconds "$TIMEOUT_SECONDS"
    )

    if [ -n "$BRIEFING_SOURCE_FILE" ]; then
        SESSION_BRIEFING_ARGS+=(--source-file "$BRIEFING_SOURCE_FILE")
    fi

    echo "Preparing briefing..." >&2
    "$SESSION_BRIEFING_CLI" "${SESSION_BRIEFING_ARGS[@]}" >/dev/null
fi

# Snapshot project memory if available
STATE_ROOT="$(resolve_state_root "$PROJECT_DIR" "$STATE_ROOT_ARG")"
PROJECT_MEMORY_SOURCE="$STATE_ROOT/project_memory/current.md"
PROJECT_MEMORY_PATH="[not provided]"
if [ -f "$PROJECT_MEMORY_SOURCE" ]; then
    PROJECT_MEMORY_PATH="$OUTPUT_DIR/context/project_memory.md"
    cp "$PROJECT_MEMORY_SOURCE" "$PROJECT_MEMORY_PATH"
fi

# Print summary
echo "Project:      $PROJECT_DIR" >&2
echo "Topic:        $TOPIC_PATH" >&2
if [ "$BRIEFING_PATH" != "[not provided]" ]; then
    echo "Briefing:     $BRIEFING_PATH" >&2
fi
if [ "$SOURCE" != "file" ] && [ "$SOURCE" != "none" ]; then
    echo "Snapshot:     ${BRIEFING_SOURCE_FILE:-}" >&2
fi

# Build label list for display
PARTICIPANT_LABELS=()
for line in "${RESOLVED_LINES[@]}"; do
    IFS='|' read -r _ _ label <<<"$line"
    PARTICIPANT_LABELS+=("$label")
done
echo "Participants: $(join_by_comma "${PARTICIPANT_LABELS[@]}")" >&2

if [ "$PROJECT_MEMORY_PATH" != "[not provided]" ]; then
    echo "Proj memory:  $PROJECT_MEMORY_PATH" >&2
fi

PROMPT_TEMPLATE="$AGENT_TOOLS_ROOT/prompts/agent-discuss/discussant_prompt.md"
[ -f "$PROMPT_TEMPLATE" ] || {
    echo "Error: prompt template not found: $PROMPT_TEMPLATE" >&2
    exit 1
}

# Run each discussant
for line in "${RESOLVED_LINES[@]}"; do
    IFS='|' read -r driver model label <<<"$line"

    # Unique output file per label (handles duplicate drivers with different models)
    OUTPUT_PATH="$OUTPUT_DIR/opinions/${label}.md"
    TMP_OUTPUT="$(mktemp "$OUTPUT_DIR/opinions/.${label}.XXXXXX")"
    RUN_LOG="$OUTPUT_DIR/opinions/${label}.run.log"
    PROMPT="$(render_discussant_prompt "$PROMPT_TEMPLATE" "$TOPIC_PATH" "$BRIEFING_PATH" "$PROJECT_MEMORY_PATH" "$OUTPUT_PATH")"

    echo "Running discussant: $label (driver=$driver${model:+, model=$model})" >&2

    if run_agent \
        --driver "$driver" \
        --project-dir "$PROJECT_DIR" \
        --prompt "$PROMPT" \
        --output "$TMP_OUTPUT" \
        --run-log "$RUN_LOG" \
        --timeout "$TIMEOUT_SECONDS" \
        --model "$model"; then
        :
    else
        driver_exit=$?
        if [ "$driver_exit" -eq 124 ]; then
            echo "Error: discussant timed out: $label (see $RUN_LOG)" >&2
        else
            echo "Error: discussant failed: $label (exit $driver_exit, see $RUN_LOG)" >&2
        fi
        exit "$driver_exit"
    fi

    if [ -s "$OUTPUT_PATH" ]; then
        rm -f "$TMP_OUTPUT"
    elif [ -s "$TMP_OUTPUT" ]; then
        mv "$TMP_OUTPUT" "$OUTPUT_PATH"
    else
        echo "Error: discussant produced no opinion file: $label (see $RUN_LOG)" >&2
        exit 1
    fi

    "$EXTRACT_VERDICTS" --validate-one "$OUTPUT_PATH"

    if [ "$KEEP_RUN_LOG" -eq 1 ]; then
        :
    else
        rm -f "$RUN_LOG"
    fi
done

VERDICTS_PATH="$OUTPUT_DIR/verdicts.md"
"$EXTRACT_VERDICTS" "$OUTPUT_DIR/opinions" >"$VERDICTS_PATH"

echo "Discussion packet ready: $OUTPUT_DIR" >&2
echo "Verdicts summary:        $VERDICTS_PATH" >&2
printf '%s\n' "$OUTPUT_DIR"
