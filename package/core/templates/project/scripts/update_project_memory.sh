#!/usr/bin/env bash

set -euo pipefail

# Resolve agent-notebook root
AGENT_NOTEBOOK_ROOT="${AGENT_NOTEBOOK_ROOT:-__CORE_ROOT__}"
AGENT_TOOLS_ROOT="${AGENT_TOOLS_ROOT:-${AGENT_NOTEBOOK_ROOT:-$HOME/.local/share/agent-notebook}}"
export AGENT_NOTEBOOK_ROOT
export AGENT_TOOLS_ROOT

# shellcheck source=/dev/null
source "$AGENT_TOOLS_ROOT/lib/run_agent.sh"

PROJECT_DOC_REL_DEFAULT="__PROJECT_DOC_REL__"
PROJECT_CONTRACT_REL_DEFAULT="__PROJECT_CONTRACT_REL__"

usage() {
    cat <<'EOF'
Usage:
  update_project_memory.sh [options]

Options:
  --project-dir DIR         Project root. Default: current directory
  --project-doc RELPATH     Mainline doc path relative to project root
  --project-contract RELPATH
                            Stable project contract path relative to project root
  --driver NAME             qodercli | claude | codex. Default: qodercli
                            (v1 alias: --backend)
  --model MODEL             Model override for the driver
  --timeout-seconds N       Driver timeout in seconds. Default: 600
  --rebuild                 Rebuild current.md from notes already recorded in state.json
  --note PATH               Explicit daily note path. Repeatable.
  --keep-run-log            Keep driver run log even on success
  -h, --help                Show this help
EOF
}

PROJECT_DIR="$(pwd)"
PROJECT_DOC_REL="$PROJECT_DOC_REL_DEFAULT"
PROJECT_CONTRACT_REL="$PROJECT_CONTRACT_REL_DEFAULT"
DRIVER="__DRIVER__"
MODEL=""
TIMEOUT_SECONDS="__TIMEOUT_SECONDS__"
REBUILD=0
KEEP_RUN_LOG=0
declare -a EXPLICIT_NOTES=()

while [[ $# -gt 0 ]]; do
    case "$1" in
        --project-dir) PROJECT_DIR="$2"; shift 2 ;;
        --project-doc) PROJECT_DOC_REL="$2"; shift 2 ;;
        --project-contract) PROJECT_CONTRACT_REL="$2"; shift 2 ;;
        --driver|--backend) DRIVER="$2"; shift 2 ;;
        --model) MODEL="$2"; shift 2 ;;
        --timeout-seconds) TIMEOUT_SECONDS="$2"; shift 2 ;;
        --rebuild) REBUILD=1; shift ;;
        --note) EXPLICIT_NOTES+=("$2"); shift 2 ;;
        --keep-run-log) KEEP_RUN_LOG=1; shift ;;
        -h|--help) usage; exit 0 ;;
        *) echo "Unknown option: $1" >&2; usage >&2; exit 1 ;;
    esac
done

# Validate driver
[ -f "$AGENT_TOOLS_ROOT/drivers/${DRIVER}.sh" ] || {
    echo "Error: unsupported driver: $DRIVER (no script at $AGENT_TOOLS_ROOT/drivers/${DRIVER}.sh)" >&2
    exit 1
}

case "$TIMEOUT_SECONDS" in
    ''|*[!0-9]*)
        echo "Error: --timeout-seconds must be a positive integer" >&2
        exit 1
        ;;
esac

PROJECT_DIR="$(cd "$PROJECT_DIR" && pwd)"
PROJECT_DOC_PATH="$PROJECT_DIR/$PROJECT_DOC_REL"
PROJECT_CONTRACT_PATH="$PROJECT_DIR/$PROJECT_CONTRACT_REL"

# Resolve STATE_ROOT by detection
# shellcheck source=/dev/null
source "$AGENT_TOOLS_ROOT/lib/resolve_state_root.sh"
STATE_ROOT="$(resolve_state_root "$PROJECT_DIR")"

MEMORY_DIR="$STATE_ROOT/project_memory"
CONTRACT_PATH="$MEMORY_DIR/CONTRACT.md"
PROMPT_TEMPLATE_PATH="$MEMORY_DIR/UPDATE_PROMPT.md"
CURRENT_PATH="$MEMORY_DIR/current.md"
STATE_PATH="$MEMORY_DIR/state.json"
DAILY_ROOT="$STATE_ROOT/daily_note"
RUN_LOG="$MEMORY_DIR/${DRIVER}.run.log"
NOW_ISO="$(date -Iseconds)"

for path in "$CONTRACT_PATH" "$PROMPT_TEMPLATE_PATH" "$CURRENT_PATH" "$STATE_PATH" "$PROJECT_CONTRACT_PATH" "$PROJECT_DOC_PATH"; do
    if [ ! -f "$path" ]; then
        echo "Error: required file not found: $path" >&2
        exit 1
    fi
done

mkdir -p "$MEMORY_DIR"

TMP_OUTPUT="$(mktemp "$MEMORY_DIR/.current.XXXXXX")"
TMP_PROMPT="$(mktemp "$MEMORY_DIR/.prompt.XXXXXX")"
TMP_NOTES="$(mktemp "$MEMORY_DIR/.notes.XXXXXX")"

cleanup() {
    rm -f "$TMP_OUTPUT" "$TMP_PROMPT" "$TMP_NOTES"
}
trap cleanup EXIT

python3 - "$PROJECT_DIR" "$STATE_PATH" "$DAILY_ROOT" "$REBUILD" "$TMP_NOTES" ${EXPLICIT_NOTES[@]+"${EXPLICIT_NOTES[@]}"} <<'PY'
import json
import sys
from pathlib import Path

project_dir = Path(sys.argv[1]).resolve()
state_path = Path(sys.argv[2]).resolve()
daily_root = Path(sys.argv[3]).resolve()
rebuild = sys.argv[4] == "1"
out_path = Path(sys.argv[5]).resolve()
explicit = [Path(p) for p in sys.argv[6:]]

state = json.loads(state_path.read_text(encoding="utf-8"))
processed = state.get("processed_notes", [])

def normalize_note(path_like: Path) -> Path:
    p = path_like
    if not p.is_absolute():
        p = (project_dir / p).resolve()
    return p

def is_real_daily_note(path: Path) -> bool:
    try:
        rel = path.relative_to(daily_root)
    except ValueError:
        return False
    return all(not part.startswith(".") for part in rel.parts)

selected = []
mode = "incremental"

if explicit:
    selected = [normalize_note(p) for p in explicit]
    mode = "explicit"
elif rebuild:
    selected = [(daily_root / rel).resolve() for rel in processed]
    mode = "rebuild"
else:
    all_notes = sorted(p for p in daily_root.rglob("*.md") if is_real_daily_note(p))
    processed_set = {str((daily_root / rel).resolve()) for rel in processed}
    selected = [p.resolve() for p in all_notes if str(p.resolve()) not in processed_set]
    mode = "incremental"

selected = [p for p in selected if p.is_file() and is_real_daily_note(p)]
payload = {
    "mode": mode,
    "selected_abs": [str(p) for p in selected],
    "selected_rel": [str(p.relative_to(daily_root)) for p in selected],
}
out_path.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
PY

[ -s "$TMP_NOTES" ] || {
    echo "Error: failed to prepare note selection" >&2
    exit 1
}

read -r NOTE_COUNT MODE < <(python3 - "$TMP_NOTES" <<'PY'
import json
import sys

payload = json.load(open(sys.argv[1], encoding="utf-8"))
print(len(payload["selected_abs"]), payload["mode"])
PY
)

if [ "$NOTE_COUNT" = "0" ]; then
    echo "No daily notes selected. Nothing to update."
    exit 0
fi

python3 - "$PROMPT_TEMPLATE_PATH" "$TMP_PROMPT" "$PROJECT_DIR" "$NOW_ISO" "$MODE" "$CONTRACT_PATH" "$PROJECT_CONTRACT_PATH" "$PROJECT_DOC_PATH" "$CURRENT_PATH" "$STATE_PATH" "$TMP_NOTES" <<'PY'
import json
import sys
from pathlib import Path

template_path = Path(sys.argv[1])
out_path = Path(sys.argv[2])
project_root = sys.argv[3]
now_iso = sys.argv[4]
mode = sys.argv[5]
contract_path = Path(sys.argv[6])
project_contract_path = Path(sys.argv[7])
project_doc_path = Path(sys.argv[8])
current_path = Path(sys.argv[9])
state_path = Path(sys.argv[10])
notes_json_path = Path(sys.argv[11])

template = template_path.read_text(encoding="utf-8")
notes_meta = json.loads(notes_json_path.read_text(encoding="utf-8"))
state_payload = json.loads(state_path.read_text(encoding="utf-8"))

def read_text(path: Path) -> str:
    return path.read_text(encoding="utf-8").strip()

notes_blocks = []
for rel, abs_path in zip(notes_meta["selected_rel"], notes_meta["selected_abs"]):
    content = Path(abs_path).read_text(encoding="utf-8").strip()
    notes_blocks.append(f"### {rel}\n\n{content}")

replacements = {
    "__PROJECT_ROOT__": project_root,
    "__MODE__": mode,
    "__NOW__": now_iso,
    "__CONTRACT__": read_text(contract_path),
    "__PROJECT_CONTRACT__": read_text(project_contract_path),
    "__PROJECT_DOC__": read_text(project_doc_path),
    "__CURRENT__": read_text(current_path),
    "__STATE_SUMMARY__": (
        f"- last_updated: {state_payload.get('last_updated')}\n"
        f"- last_processed_date: {state_payload.get('last_processed_date')}\n"
        f"- processed_notes_count: {len(state_payload.get('processed_notes', []))}"
    ),
    "__NOTES__": "\n\n".join(notes_blocks),
}

for key, value in replacements.items():
    template = template.replace(key, value)

out_path.write_text(template, encoding="utf-8")
PY

PROMPT="$(cat "$TMP_PROMPT")"

# Use shared run_agent() instead of inline case statement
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
    status=$?
    if [ "$status" -eq 124 ]; then
        echo "Error: driver timed out after ${TIMEOUT_SECONDS}s" >&2
    else
        echo "Error: driver failed with exit code $status" >&2
    fi
    echo "Run log: $RUN_LOG" >&2
    exit "$status"
fi

[ -s "$TMP_OUTPUT" ] || {
    echo "Error: driver produced empty output" >&2
    [ -f "$RUN_LOG" ] && echo "Run log: $RUN_LOG" >&2
    exit 1
}

FIRST_NONEMPTY="$(python3 - "$TMP_OUTPUT" <<'PY'
import sys
for line in open(sys.argv[1], encoding="utf-8"):
    stripped = line.strip()
    if stripped:
        print(stripped)
        break
PY
)"

[ "$FIRST_NONEMPTY" = "# Project Memory" ] || {
    echo "Error: driver output does not start with '# Project Memory'" >&2
    echo "Run log: $RUN_LOG" >&2
    exit 1
}

mv "$TMP_OUTPUT" "$CURRENT_PATH"

python3 - "$STATE_PATH" "$TMP_NOTES" "$NOW_ISO" <<'PY'
import json
import sys
from pathlib import Path

state_path = Path(sys.argv[1])
notes_path = Path(sys.argv[2])
now_iso = sys.argv[3]

state = json.loads(state_path.read_text(encoding="utf-8"))
notes_meta = json.loads(notes_path.read_text(encoding="utf-8"))

processed = list(state.get("processed_notes", []))
for rel in notes_meta.get("selected_rel", []):
    if rel not in processed:
        processed.append(rel)

last_processed_date = state.get("last_processed_date")
for rel in notes_meta.get("selected_rel", []):
    date_prefix = rel.split("/", 1)[0]
    if last_processed_date is None or date_prefix > last_processed_date:
        last_processed_date = date_prefix

state["processed_notes"] = processed
state["last_processed_date"] = last_processed_date
state["last_updated"] = now_iso

state_path.write_text(json.dumps(state, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
PY

if [ "$KEEP_RUN_LOG" -eq 1 ]; then
    :
elif [ -s "$RUN_LOG" ]; then
    :
else
    rm -f "$RUN_LOG"
fi

echo "Updated: $CURRENT_PATH"
