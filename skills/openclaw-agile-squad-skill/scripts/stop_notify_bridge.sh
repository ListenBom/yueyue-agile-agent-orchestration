#!/usr/bin/env bash
set -euo pipefail
PROJECT_DIR="${1:-}"
if [[ -z "$PROJECT_DIR" ]]; then
  echo "usage: stop_notify_bridge.sh <project_dir>" >&2
  exit 1
fi
PID_FILE="$PROJECT_DIR/kanban/.notify_bridge.pid"
if [[ ! -f "$PID_FILE" ]]; then
  echo "notify_bridge not running"
  exit 0
fi
pid="$(cat "$PID_FILE")"
if kill -0 "$pid" 2>/dev/null; then
  kill "$pid" || true
fi
rm -f "$PID_FILE"
echo "notify_bridge stopped pid=$pid"