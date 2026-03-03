#!/usr/bin/env bash
set -euo pipefail
PROJECT_DIR="${1:-}"
STAGE="${2:-unknown}"
PROGRESS="${3:-}"
DETAIL="${4:-}"
LEVEL="${5:-info}"
CRED_FILE="${6:-}"
DEDUP_WINDOW_SEC="${NOTIFY_DEDUP_WINDOW_SEC:-3}"
if [[ -z "$PROJECT_DIR" ]]; then
  echo "usage: notify.sh <project_dir> <stage> <progress> <detail> [level] [credential]" >&2
  exit 1
fi
KANBAN_DIR="$PROJECT_DIR/kanban"
TS="$(date -Iseconds)"
TS_EPOCH="$(date +%s)"
QUEUE_FILE="$KANBAN_DIR/notify_queue.jsonl"
LOG_FILE="$KANBAN_DIR/notifications.log"
DEDUP_FILE="$KANBAN_DIR/.notify_dedupe.tsv"

mkdir -p "$KANBAN_DIR"
touch "$DEDUP_FILE"

KEY="${STAGE}|${LEVEL}|${CRED_FILE}|${PROGRESS}"
LAST_TS="$(awk -F'\t' -v k="$KEY" '$1==k{print $2}' "$DEDUP_FILE" | tail -n 1)"
if [[ -n "${LAST_TS:-}" ]]; then
  DELTA=$((TS_EPOCH - LAST_TS))
  if (( DELTA >= 0 && DELTA < DEDUP_WINDOW_SEC )); then
    printf '[%s] dedup_skip | %s | %ss\n' "$TS" "$KEY" "$DELTA" >> "$LOG_FILE"
    exit 0
  fi
fi

# 更新去重状态（按 key 覆盖）
awk -F'\t' -v k="$KEY" '$1!=k{print $0}' "$DEDUP_FILE" > "$DEDUP_FILE.tmp" || true
mv "$DEDUP_FILE.tmp" "$DEDUP_FILE"
printf '%s\t%s\n' "$KEY" "$TS_EPOCH" >> "$DEDUP_FILE"

python3 - "$TS" "$STAGE" "$LEVEL" "$PROGRESS" "$DETAIL" "$CRED_FILE" >> "$QUEUE_FILE" <<'PY'
import json,sys
print(json.dumps({
  "ts": sys.argv[1],
  "stage": sys.argv[2],
  "level": sys.argv[3],
  "progress": sys.argv[4],
  "detail": sys.argv[5],
  "credential": sys.argv[6]
}, ensure_ascii=False))
PY

printf '[%s] %s | %s | %s\n' "$TS" "$STAGE" "$PROGRESS" "$DETAIL" >> "$LOG_FILE"
