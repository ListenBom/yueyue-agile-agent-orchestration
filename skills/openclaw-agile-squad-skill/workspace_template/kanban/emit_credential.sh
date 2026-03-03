#!/usr/bin/env bash
set -euo pipefail
PROJECT_DIR="${1:-}"
TRACE_ID="${2:-}"
RESULT="${3:-}"   # done|rejected
DETAIL="${4:-}"

if [[ -z "$PROJECT_DIR" || -z "$TRACE_ID" || -z "$RESULT" ]]; then
  echo "usage: emit_credential.sh <project_dir> <trace_id> <done|rejected> [detail]" >&2
  exit 1
fi
if [[ "$RESULT" != "done" && "$RESULT" != "rejected" ]]; then
  echo "result must be done|rejected" >&2
  exit 1
fi

STATE_DIR="$PROJECT_DIR/kanban/states"
mkdir -p "$STATE_DIR"
FILE="$STATE_DIR/$TRACE_ID.$RESULT"
printf '%s\n' "${DETAIL:-$(date -Iseconds)}" > "$FILE"
echo "$FILE"
