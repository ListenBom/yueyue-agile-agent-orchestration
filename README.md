# Yueyue Agile Agent Orchestration Skill

Multi-agent agile workflow for OpenClaw:
- Roles: Orchestrator / PO / SM / Architect / Backend / Frontend / QA
- Flow: team-tasks DAG (backlog -> sprint -> arch -> impl -> qa -> review -> delivery)
- Execution: Agent optimizes prompts, CLI executes code

## Included
- `skills/agile-agent-orchestration/` (main workflow skill)
- `skills/team-tasks/` (task DAG engine)
- `content/agent-orchestration/` (PRD, prompt registry, runbooks, templates)

## Quick Start
```bash
./bootstrap.sh
export TEAM_TASKS_DIR="$HOME/.openclaw/workspace/content/agent-orchestration/team-tasks-data"
python3 "$HOME/.openclaw/workspace/skills/team-tasks/scripts/task_manager.py" --help
```

## Notes
- Frontend tasks must preload `frontend-design` skill.
- Delivery gate: unit + functional + black-box + architect review.
