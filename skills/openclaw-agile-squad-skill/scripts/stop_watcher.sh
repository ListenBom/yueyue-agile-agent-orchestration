#!/usr/bin/env bash
set -euo pipefail
PROJECT_DIR="${1:-}"
if [[ -z "$PROJECT_DIR" ]]; then
  echo "usage: stop_watcher.sh <project_dir>" >&2
  exit 1
fi
PID_FILE="$PROJECT_DIR/kanban/.watcher.pid"
if [[ ! -f "$PID_FILE" ]]; then
  echo "watcher not running (pid file missing)"
  exit 0
fi
PID="$(cat "$PID_FILE")"
if kill -0 "$PID" 2>/dev/null; then
  kill "$PID" || true
  echo "watcher stopped pid=$PID"
else
  echo "stale pid file removed pid=$PID"
fi
rm -f "$PID_FILE"
