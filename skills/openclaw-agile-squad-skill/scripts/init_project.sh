#!/usr/bin/env bash
set -euo pipefail
PROJECT_NAME="${1:-}"
WORKSPACE_DIR="${2:-/root/.openclaw/workspace}"
WATCHER_INTERVAL="${3:-2}"
DISPATCHER_INTERVAL="${4:-2}"
EXECUTOR_MODE="${EXECUTOR_MODE:-subagent}"  # subagent|process
if [[ -z "$PROJECT_NAME" ]]; then
  echo "usage: init_project.sh <project_name> [workspace_dir] [watcher_interval] [dispatcher_interval]" >&2
  exit 1
fi
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
PROJECT_DIR="$WORKSPACE_DIR/$PROJECT_NAME"

mkdir -p "$PROJECT_DIR"
cp -a "$SKILL_DIR/workspace_template/." "$PROJECT_DIR/"

# 目录规范化（避免项目根目录散乱）
mkdir -p \
  "$PROJECT_DIR/docs/domains/init" \
  "$PROJECT_DIR/src" \
  "$PROJECT_DIR/tests" \
  "$PROJECT_DIR/logs" \
  "$PROJECT_DIR/artifacts" \
  "$PROJECT_DIR/kanban/states" \
  "$PROJECT_DIR/kanban/sprints"

# Ensure executable scripts inside project template
chmod +x "$PROJECT_DIR/kanban/master_action.sh" "$PROJECT_DIR/kanban/dispatcher.sh" "$PROJECT_DIR/kanban/notify.sh" "$PROJECT_DIR/kanban/notify_bridge.py" "$PROJECT_DIR/kanban/notify_transport.sh" "$PROJECT_DIR/kanban/notify_sender.py" "$PROJECT_DIR/kanban/emit_credential.sh" "$PROJECT_DIR/kanban/pop_dispatch.py" "$PROJECT_DIR/kanban/subagent_orchestrate_once.py" "$PROJECT_DIR/kanban/subagent_finalize.py" 2>/dev/null || true

# Init notify sender config (default disabled unless target provided)
NOTIFY_CHANNEL="${NOTIFY_CHANNEL:-telegram}"
NOTIFY_TARGET="${NOTIFY_TARGET:-}"
NOTIFY_ENABLED="false"
if [[ -n "$NOTIFY_TARGET" ]]; then
  NOTIFY_ENABLED="true"
else
  echo "[warn] notify target missing: full push disabled (set NOTIFY_TARGET to enable)" >&2
  touch "$PROJECT_DIR/kanban/.notify_misconfigured"
fi
cat > "$PROJECT_DIR/kanban/notify_sender.json" <<JSON
{
  "enabled": $NOTIFY_ENABLED,
  "channel": "$NOTIFY_CHANNEL",
  "target": "$NOTIFY_TARGET"
}
JSON

# ensure core files for subagent loop exist
touch "$PROJECT_DIR/kanban/dispatch_queue.jsonl" "$PROJECT_DIR/kanban/broadcasts.jsonl" "$PROJECT_DIR/kanban/notify_queue.jsonl" "$PROJECT_DIR/kanban/master_decisions.jsonl"

# Auto start watcher + notify chain as part of init flow.
# Dispatcher is optional now:
# - subagent mode (default): master should dispatch with sessions_spawn tool.
# - process mode: start legacy dispatcher/opencode_wrapper loop.
"$SCRIPT_DIR/ensure_single_runtime.sh" "$PROJECT_DIR"
"$SCRIPT_DIR/start_watcher.sh" "$PROJECT_DIR" "$WATCHER_INTERVAL" "$SCRIPT_DIR/master_callback.sh"
if [[ "$EXECUTOR_MODE" == "process" ]]; then
  "$SCRIPT_DIR/start_dispatcher.sh" "$PROJECT_DIR" "$DISPATCHER_INTERVAL" "$SKILL_DIR/opencode_wrapper.py"
fi
"$SCRIPT_DIR/start_notify_bridge.sh" "$PROJECT_DIR" "$WATCHER_INTERVAL"
"$SCRIPT_DIR/start_notify_sender.sh" "$PROJECT_DIR" "$WATCHER_INTERVAL"

echo "project initialized: $PROJECT_DIR"
echo "executor_mode: $EXECUTOR_MODE"
echo "watcher: $(cat "$PROJECT_DIR/kanban/.watcher.pid")"
if [[ -f "$PROJECT_DIR/kanban/.dispatcher.pid" ]] && kill -0 "$(cat "$PROJECT_DIR/kanban/.dispatcher.pid")" 2>/dev/null; then
  echo "dispatcher: $(cat "$PROJECT_DIR/kanban/.dispatcher.pid")"
else
  echo "dispatcher: not started (use EXECUTOR_MODE=process for legacy loop)"
fi