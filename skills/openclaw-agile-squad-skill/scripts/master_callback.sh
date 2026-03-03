#!/usr/bin/env bash
set -euo pipefail
PROJECT_DIR="${1:-}"
LEVEL="${2:-}"
CRED_FILE="${3:-}"
if [[ -z "$PROJECT_DIR" || -z "$LEVEL" || -z "$CRED_FILE" ]]; then
  echo "usage: master_callback.sh <project_dir> <level> <credential_file>" >&2
  exit 1
fi
KANBAN_DIR="$PROJECT_DIR/kanban"
INBOX="$KANBAN_DIR/master_inbox.jsonl"
DECISIONS="$KANBAN_DIR/master_decisions.jsonl"
BROADCASTS="$KANBAN_DIR/broadcasts.jsonl"
ACTION_SCRIPT="$KANBAN_DIR/master_action.sh"
NOTIFY_SCRIPT="$KANBAN_DIR/notify.sh"
CALLBACK_LOCK="$KANBAN_DIR/.callback.lock"
CALLBACK_SEEN="$KANBAN_DIR/.processed_callbacks"
mkdir -p "$KANBAN_DIR"
touch "$CALLBACK_SEEN" "$BROADCASTS"
TS="$(date -Iseconds)"

notify(){
  local stage="$1"
  local progress="$2"
  local detail="$3"
  if [[ -x "$NOTIFY_SCRIPT" ]]; then
    "$NOTIFY_SCRIPT" "$PROJECT_DIR" "$stage" "$progress" "$detail" "$LEVEL" "$CRED_FILE" || true
  fi
}

# 幂等门禁：同凭证只回调一次，避免重复推进状态机
exec 8<>"$CALLBACK_LOCK"
flock -x 8
if grep -Fxq "$CRED_FILE" "$CALLBACK_SEEN"; then
  printf '{"ts":"%s","result":"ignored_duplicate_callback","credential":"%s"}\n' "$TS" "$CRED_FILE" >> "$DECISIONS"
  flock -u 8
  notify "duplicate_ignored" "重复凭证已忽略" "$CRED_FILE"
  echo "master_callback duplicate ignored: level=$LEVEL credential=$CRED_FILE"
  exit 0
fi
echo "$CRED_FILE" >> "$CALLBACK_SEEN"
flock -u 8

# 1) watcher -> 主控收件箱（只记录，不改状态）
printf '{"ts":"%s","source":"watcher","level":"%s","credential":"%s"}\n' "$TS" "$LEVEL" "$CRED_FILE" >> "$INBOX"

# 2) 进度广播（强制）
printf '{"ts":"%s","stage":"callback_received","level":"%s","credential":"%s","progress":"凭证已命中，主控开始决策"}\n' "$TS" "$LEVEL" "$CRED_FILE" >> "$BROADCASTS"
notify "callback_received" "凭证已命中，主控开始决策" "$CRED_FILE"

# 3) 通知主控有待决策事件
touch "$KANBAN_DIR/.needs_main_agent"

# 4) 如果存在主控动作脚本，则异步交由主控脚本判断下一步（决策权在主控，不在 watcher）
if [[ -x "$ACTION_SCRIPT" ]]; then
  nohup "$ACTION_SCRIPT" "$PROJECT_DIR" "$LEVEL" "$CRED_FILE" >> "$KANBAN_DIR/master_action.log" 2>&1 &
  APID=$!
  printf '{"ts":"%s","result":"queued","credential":"%s","action_pid":%d}\n' "$TS" "$CRED_FILE" "$APID" >> "$DECISIONS"
  notify "action_queued" "状态机决策已入队" "pid=$APID credential=$CRED_FILE"
else
  notify "action_missing" "未找到 master_action.sh，无法推进状态机" "$CRED_FILE"
fi

echo "master_callback handled: level=$LEVEL credential=$CRED_FILE"