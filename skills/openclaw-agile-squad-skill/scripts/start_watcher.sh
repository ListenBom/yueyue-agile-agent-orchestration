#!/usr/bin/env bash
set -euo pipefail
PROJECT_DIR="${1:-}"
if [[ -z "$PROJECT_DIR" ]]; then
  echo "usage: start_watcher.sh <project_dir> [interval_sec]" >&2
  exit 1
fi
INTERVAL="${2:-3}"
MASTER_CALLBACK="${3:-}"
PID_FILE="$PROJECT_DIR/kanban/.watcher.pid"
LOG_FILE="$PROJECT_DIR/kanban/watcher.log"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
mkdir -p "$PROJECT_DIR/kanban"
if [[ -z "$MASTER_CALLBACK" ]]; then
  MASTER_CALLBACK="$SCRIPT_DIR/master_callback.sh"
fi
if [[ -f "$PID_FILE" ]] && kill -0 "$(cat "$PID_FILE")" 2>/dev/null; then
  echo "watcher already running pid=$(cat "$PID_FILE")"
  exit 0
fi
nohup "$SCRIPT_DIR/watcher_loop.sh" "$PROJECT_DIR" "$INTERVAL" "$MASTER_CALLBACK" >> "$LOG_FILE" 2>&1 &
echo $! > "$PID_FILE"
echo "watcher started pid=$! pid_file=$PID_FILE callback=$MASTER_CALLBACK"
