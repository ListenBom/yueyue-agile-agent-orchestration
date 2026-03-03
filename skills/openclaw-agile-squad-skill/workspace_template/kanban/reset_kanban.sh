#!/usr/bin/env bash
set -euo pipefail
PROJECT_DIR="${1:-}"
ARCHIVE_TAG="${2:-$(date +%Y%m%d-%H%M%S)}"
if [[ -z "$PROJECT_DIR" ]]; then
  echo "usage: reset_kanban.sh <project_dir> [archive_tag]" >&2
  exit 1
fi
K="$PROJECT_DIR/kanban"
mkdir -p "$K/archive/$ARCHIVE_TAG" "$K/states"
shopt -s nullglob
for f in "$K"/states/*.done "$K"/states/*.rejected; do mv "$f" "$K/archive/$ARCHIVE_TAG/"; done
: > "$K/.processed_credentials"
: > "$K/.processed_callbacks"
: > "$K/dispatch_queue.jsonl"
: > "$K/broadcasts.jsonl"
: > "$K/notify_queue.jsonl"
: > "$K/master_decisions.jsonl"
: > "$K/master_inbox.jsonl"
rm -f "$K/.needs_main_agent" "$K/.retry_counts.json"
echo "reset complete: $K (archive=$ARCHIVE_TAG)"
