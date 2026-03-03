#!/usr/bin/env bash
set -euo pipefail
PROJECT_DIR="${1:-}"
PAYLOAD_JSON="${2:-}"
if [[ -z "$PROJECT_DIR" || -z "$PAYLOAD_JSON" ]]; then
  echo "usage: notify_transport.sh <project_dir> <payload_json>" >&2
  exit 2
fi
KANBAN_DIR="$PROJECT_DIR/kanban"
OUTBOX="$KANBAN_DIR/notify_outbox.jsonl"
mkdir -p "$KANBAN_DIR"
# 默认传输层：写入 outbox。由上层（主控会话）负责真正 message 推送。
printf '%s\n' "$PAYLOAD_JSON" >> "$OUTBOX"
echo "queued_to_outbox"
