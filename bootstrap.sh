#!/usr/bin/env bash
set -euo pipefail
WORKSPACE="${1:-$HOME/.openclaw/workspace}"
mkdir -p "$WORKSPACE/skills" "$WORKSPACE/content/agent-orchestration"
cp -r ./skills/agile-agent-orchestration "$WORKSPACE/skills/"
cp -r ./skills/team-tasks "$WORKSPACE/skills/"
cp -r ./content/agent-orchestration/* "$WORKSPACE/content/agent-orchestration/"
mkdir -p "$WORKSPACE/content/agent-orchestration/team-tasks-data"
echo "Installed to $WORKSPACE"
echo "Next: export TEAM_TASKS_DIR=$WORKSPACE/content/agent-orchestration/team-tasks-data"
echo "Then run: python3 $WORKSPACE/skills/team-tasks/scripts/task_manager.py --help"
