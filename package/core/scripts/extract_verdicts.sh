#!/bin/bash

set -euo pipefail

usage() {
    cat <<'EOF'
Usage:
  extract_verdicts.sh OPINIONS_DIR
  extract_verdicts.sh --validate-one /path/to/opinion.md
EOF
}

extract_last_verdict_block() {
    awk '
        /^<!--[[:space:]]*verdict[[:space:]]*-->$/ {
            in_block = 1
            block = $0 ORS
            next
        }
        in_block {
            block = block $0 ORS
            if ($0 ~ /^<!--[[:space:]]*\/verdict[[:space:]]*-->$/) {
                last = block
                in_block = 0
                block = ""
            }
        }
        END {
            if (last != "") {
                printf "%s", last
            }
        }
    ' "$1"
}

extract_field() {
    awk -F':' -v key="$2" '
        $1 ~ "^[[:space:]]*" key "[[:space:]]*$" {
            value = $0
            sub("^[[:space:]]*" key "[[:space:]]*:[[:space:]]*", "", value)
            sub("[[:space:]]*$", "", value)
            print value
            exit
        }
    ' <<<"$1"
}

print_key_points() {
    awk '
        /^[[:space:]]*key_points:[[:space:]]*$/ {
            in_points = 1
            next
        }
        in_points && /^[[:space:]]*-[[:space:]]+/ {
            print
            next
        }
        in_points {
            exit
        }
    ' <<<"$1"
}

is_known_verdict() {
    case "$1" in
        accept|minor_revision|major_revision|reject) return 0 ;;
        *) return 1 ;;
    esac
}

is_known_confidence() {
    case "$1" in
        high|medium|low) return 0 ;;
        *) return 1 ;;
    esac
}

validate_one() {
    local file="$1"
    local block
    local verdict
    local confidence

    [ -f "$file" ] || {
        echo "Error: opinion file not found: $file" >&2
        return 1
    }

    block="$(extract_last_verdict_block "$file")"
    [ -n "$block" ] || {
        echo "Error: verdict block not found in $file" >&2
        return 1
    }

    verdict="$(extract_field "$block" "verdict")"
    confidence="$(extract_field "$block" "confidence")"

    is_known_verdict "$verdict" || {
        echo "Error: invalid verdict in $file: $verdict" >&2
        return 1
    }

    is_known_confidence "$confidence" || {
        echo "Error: invalid confidence in $file: $confidence" >&2
        return 1
    }

    return 0
}

if [ "$#" -eq 0 ]; then
    usage >&2
    exit 1
fi

if [ "$1" = "--validate-one" ]; then
    [ "$#" -eq 2 ] || {
        usage >&2
        exit 1
    }
    validate_one "$2"
    exit 0
fi

[ "$#" -eq 1 ] || {
    usage >&2
    exit 1
}

OPINIONS_DIR="$1"
[ -d "$OPINIONS_DIR" ] || {
    echo "Error: directory not found: $OPINIONS_DIR" >&2
    exit 1
}

echo "# Verdict Summary"
echo

found_any=0
for f in "$OPINIONS_DIR"/*.md; do
    [ -f "$f" ] || continue
    found_any=1
    validate_one "$f"
    block="$(extract_last_verdict_block "$f")"
    verdict="$(extract_field "$block" "verdict")"
    confidence="$(extract_field "$block" "confidence")"
    agent="$(basename "$f" .md)"

    echo "## $agent"
    echo
    echo "- verdict: $verdict"
    echo "- confidence: $confidence"
    if key_points="$(print_key_points "$block")" && [ -n "$key_points" ]; then
        printf '%s\n' "$key_points"
    fi
    echo
done

if [ "$found_any" -eq 0 ]; then
    echo "Error: no opinion files found in $OPINIONS_DIR" >&2
    exit 1
fi
