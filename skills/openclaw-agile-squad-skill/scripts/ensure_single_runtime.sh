#!/usr/bin/env bash
set -euo pipefail
PROJECT_DIR="${1:-}"
if [[ -z "$PROJECT_DIR" ]]; then
  echo "usage: ensure_single_runtime.sh <project_dir>" >&2
  exit 1
fi
KANBAN_DIR="$PROJECT_DIR/kanban"
mkdir -p "$KANBAN_DIR"

stop_by_pidfile(){
  local pid_file="$1"
  local name="$2"
  if [[ -f "$pid_file" ]]; then
    local pid
    pid="$(cat "$pid_file" 2>/dev/null || true)"
    if [[ -n "${pid:-}" ]] && kill -0 "$pid" 2>/dev/null; then
      kill "$pid" 2>/dev/null || true
      sleep 0.2
      kill -9 "$pid" 2>/dev/null || true
      echo "$name stopped by pid=$pid"
    fi
    rm -f "$pid_file"
  fi
}

kill_match(){
  local pattern="$1"
  local pids
  pids="$(pgrep -f "$pattern" || true)"
  [[ -n "$pids" ]] || return 0
  for pid in $pids; do
    [[ "$pid" == "$$" ]] && continue
    [[ "$pid" == "$PPID" ]] && continue
    kill "$pid" 2>/dev/null || true
    sleep 0.1
    kill -9 "$pid" 2>/dev/null || true
  done
}

stop_by_pidfile "$KANBAN_DIR/.watcher.pid" "watcher"
stop_by_pidfile "$KANBAN_DIR/.dispatcher.pid" "dispatcher"
stop_by_pidfile "$KANBAN_DIR/.notify_bridge.pid" "notify_bridge"
stop_by_pidfile "$KANBAN_DIR/.notify_sender.pid" "notify_sender"

# 清理残留循环进程（历史版本可能未正确写 pidfile）
PROJECT_BASENAME="$(basename "$PROJECT_DIR")"
kill_match "watcher_loop\\.sh.*$PROJECT_DIR"
kill_match "watcher_loop\\.sh.*$PROJECT_BASENAME"
kill_match "dispatcher\\.sh.*$PROJECT_DIR"
kill_match "dispatcher\\.sh.*$PROJECT_BASENAME"
kill_match "notify_bridge\\.py.*$PROJECT_DIR"
kill_match "notify_sender\\.py.*$PROJECT_DIR"

sleep 0.3
echo "runtime normalized: $PROJECT_DIR"
