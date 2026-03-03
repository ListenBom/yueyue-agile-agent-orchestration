#!/usr/bin/env bash
set -euo pipefail
PROJECT_DIR="${1:-}"
INTERVAL="${2:-2}"
if [[ -z "$PROJECT_DIR" ]]; then
  echo "usage: start_dispatcher.sh <project_dir> [interval_sec]" >&2
  exit 1
fi
KANBAN_DIR="$PROJECT_DIR/kanban"
PID_FILE="$KANBAN_DIR/.dispatcher.pid"
LOG_FILE="$KANBAN_DIR/dispatcher_loop.log"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WRAPPER="${3:-$SCRIPT_DIR/../opencode_wrapper.py}"
DISPATCHER="$PROJECT_DIR/kanban/dispatcher.sh"
if [[ ! -x "$DISPATCHER" ]]; then
  DISPATCHER="$SCRIPT_DIR/../workspace_template/kanban/dispatcher.sh"
fi
mkdir -p "$KANBAN_DIR"
if [[ -f "$PID_FILE" ]] && kill -0 "$(cat "$PID_FILE")" 2>/dev/null; then
  echo "dispatcher already running pid=$(cat "$PID_FILE")"
  exit 0
fi
nohup bash -c "while true; do SQUAD_WRAPPER='$WRAPPER' '$DISPATCHER' '$PROJECT_DIR'; sleep '$INTERVAL'; done" >> "$LOG_FILE" 2>&1 &
echo $! > "$PID_FILE"
echo "dispatcher started pid=$! pid_file=$PID_FILE"