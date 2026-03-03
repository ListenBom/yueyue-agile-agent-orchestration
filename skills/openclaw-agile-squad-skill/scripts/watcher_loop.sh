#!/usr/bin/env bash
set -euo pipefail
PROJECT_DIR="${1:-}"
INTERVAL="${2:-3}"
MASTER_CALLBACK="${3:-}"
if [[ -z "$PROJECT_DIR" ]]; then
  echo "usage: watcher_loop.sh <project_dir> [interval_sec] [master_callback]" >&2
  exit 1
fi
STATE_DIR="$PROJECT_DIR/kanban/states"
EVENTS="$PROJECT_DIR/kanban/events.jsonl"
LOCK_FILE="$PROJECT_DIR/kanban/.watcher.lock"
PROCESSED_FILE="$PROJECT_DIR/kanban/.processed_credentials"
mkdir -p "$STATE_DIR" "$(dirname "$EVENTS")"

touch "$EVENTS" "$PROCESSED_FILE"
# 单实例门禁：同项目只允许一个 watcher_loop 活着
exec 9<>"$LOCK_FILE"
if ! flock -n 9; then
  ts="$(date -Iseconds)"
  printf '{"ts":"%s","level":"warn","msg":%q}\n' "$ts" "watcher lock busy, another watcher_loop is active" >> "$EVENTS"
  exit 0
fi

declare -A seen
# 默认不重放历史凭证，避免 watcher 重启后重复触发主控动作
shopt -s nullglob
for f in "$STATE_DIR"/*.done "$STATE_DIR"/*.rejected; do
  [[ -f "$f" ]] || continue
  b="$(basename "$f")"
  seen[$b]=1
done
# 跨重启去重：读取历史已处理凭证
while IFS= read -r cred; do
  [[ -n "$cred" ]] && seen["$cred"]=1
done < "$PROCESSED_FILE"

emit(){
  local level="$1"; shift
  local msg="$*"
  local ts
  ts="$(date -Iseconds)"
  printf '{"ts":"%s","level":"%s","msg":%q}\n' "$ts" "$level" "$msg" >> "$EVENTS"
  echo "[$ts][$level] $msg"
}

notify_master(){
  local level="$1"
  local credential="$2"
  [[ -n "$MASTER_CALLBACK" ]] || return 0
  if [[ -x "$MASTER_CALLBACK" ]]; then
    "$MASTER_CALLBACK" "$PROJECT_DIR" "$level" "$credential" || true
  fi
}

emit info "watcher started: state_dir=$STATE_DIR interval=${INTERVAL}s"
while true; do
  shopt -s nullglob
  for f in "$STATE_DIR"/*.done "$STATE_DIR"/*.rejected; do
    [[ -f "$f" ]] || continue
    b="$(basename "$f")"
    if [[ -z "${seen[$b]:-}" ]]; then
      seen[$b]=1
      echo "$b" >> "$PROCESSED_FILE"
      if [[ "$b" == *.done ]]; then
        emit done "credential detected: $b"
        notify_master done "$b"
      else
        emit rejected "credential detected: $b"
        notify_master rejected "$b"
      fi
    fi
  done
  sleep "$INTERVAL"
done
