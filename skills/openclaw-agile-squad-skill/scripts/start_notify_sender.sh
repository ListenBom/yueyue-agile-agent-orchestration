#!/usr/bin/env bash
set -euo pipefail
PROJECT_DIR="${1:-}"
INTERVAL="${2:-2}"
if [[ -z "$PROJECT_DIR" ]]; then
  echo "usage: start_notify_sender.sh <project_dir> [interval_sec]" >&2
  exit 1
fi
KANBAN_DIR="$PROJECT_DIR/kanban"
PID_FILE="$KANBAN_DIR/.notify_sender.pid"
LOG_FILE="$KANBAN_DIR/notify_sender_loop.log"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SENDER="$PROJECT_DIR/kanban/notify_sender.py"
if [[ ! -f "$SENDER" ]]; then
  SENDER="$SCRIPT_DIR/../workspace_template/kanban/notify_sender.py"
fi
mkdir -p "$KANBAN_DIR"
if [[ -f "$PID_FILE" ]] && kill -0 "$(cat "$PID_FILE")" 2>/dev/null; then
  echo "notify_sender already running pid=$(cat "$PID_FILE")"
  exit 0
fi
nohup python3 "$SENDER" "$PROJECT_DIR" "$INTERVAL" >> "$LOG_FILE" 2>&1 &
echo $! > "$PID_FILE"
echo "notify_sender started pid=$!"