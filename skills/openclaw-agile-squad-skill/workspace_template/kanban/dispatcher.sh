#!/usr/bin/env bash
set -euo pipefail
PROJECT_DIR="${1:-}"
if [[ -z "$PROJECT_DIR" ]]; then
  echo "usage: dispatcher.sh <project_dir>" >&2
  exit 1
fi
KANBAN_DIR="$PROJECT_DIR/kanban"
QUEUE_FILE="$KANBAN_DIR/dispatch_queue.jsonl"
INFLIGHT_FILE="$KANBAN_DIR/.dispatch_inflight"
DONE_FILE="$KANBAN_DIR/dispatch_done.jsonl"
DECISIONS_FILE="$KANBAN_DIR/master_decisions.jsonl"
WRAPPER="${SQUAD_WRAPPER:-/root/.openclaw/workspace/skills/openclaw-agile-squad-skill/opencode_wrapper.py}"

mkdir -p "$KANBAN_DIR"
touch "$QUEUE_FILE" "$DONE_FILE" "$DECISIONS_FILE"
[[ -f "$INFLIGHT_FILE" ]] || echo 0 > "$INFLIGHT_FILE"

exec 9<>"$INFLIGHT_FILE"
flock -n 9 || exit 0

line_count=$(wc -l < "$QUEUE_FILE" | tr -d ' ')
if [[ "$line_count" -eq 0 ]]; then
  exit 0
fi

first_line=$(head -n 1 "$QUEUE_FILE")
tail -n +2 "$QUEUE_FILE" > "$QUEUE_FILE.tmp" && mv "$QUEUE_FILE.tmp" "$QUEUE_FILE"

ts="$(date -Iseconds)"
printf '{"ts":"%s","decision":"dispatch_picked","entry":%q}\n' "$ts" "$first_line" >> "$DECISIONS_FILE"

payload=$(python3 - <<'PY' "$first_line" "$PROJECT_DIR"
import json,sys
entry=json.loads(sys.argv[1])
project_dir=sys.argv[2]
out={
  "trace_id": entry.get("trace_id","unknown-trace"),
  "project_dir": project_dir,
  "role": entry.get("role","unknown-role"),
  "action": "start-work",
  "target_doc": entry.get("target_doc",""),
  "instruction": entry.get("instruction","")
}
print(json.dumps(out,ensure_ascii=False))
PY
)

trace_id=$(python3 - <<'PY' "$first_line"
import json,sys
print(json.loads(sys.argv[1]).get('trace_id','unknown-trace'))
PY
)
start_epoch=$(date +%s)

set +e
python3 "$WRAPPER" "$payload" >> "$KANBAN_DIR/dispatcher.log" 2>&1
wrapper_rc=$?
set -e

done_file="$PROJECT_DIR/kanban/states/${trace_id}.done"
rej_file="$PROJECT_DIR/kanban/states/${trace_id}.rejected"
outcome="unknown"
if [[ -f "$done_file" ]] && [[ $(stat -c %Y "$done_file") -ge $start_epoch ]]; then
  outcome="done"
elif [[ -f "$rej_file" ]] && [[ $(stat -c %Y "$rej_file") -ge $start_epoch ]]; then
  outcome="rejected"
fi

if [[ "$outcome" == "done" ]]; then
  rc=0
elif [[ "$outcome" == "rejected" ]]; then
  rc=3
else
  rc=$wrapper_rc
fi

printf '{"ts":"%s","rc":%d,"outcome":"%s","entry":%s}\n' "$ts" "$rc" "$outcome" "$first_line" >> "$DONE_FILE"
if [[ $rc -ne 0 ]]; then
  printf '{"ts":"%s","decision":"dispatch_error","rc":%d,"outcome":"%s","entry":%q}\n' "$ts" "$rc" "$outcome" "$first_line" >> "$DECISIONS_FILE"
else
  printf '{"ts":"%s","decision":"dispatch_ok","outcome":"%s","entry":%q}\n' "$ts" "$outcome" "$first_line" >> "$DECISIONS_FILE"
fi
