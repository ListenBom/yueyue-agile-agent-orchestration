---
name: agile-agent-orchestration
description: "Run Yueyue multi-agent agile workflow: PO/SM/Architect/Backend/Frontend/QA with team-tasks DAG, prompt-first CLI execution, quality gates, and delivery handoff."
---

# Agile Agent Orchestration Skill

## When to use
Use for requests about:
- multi-agent collaboration
- panel-v1 / team-tasks / DAG flow
- role-based dispatch (PO/SM/Architect/Backend/Frontend/QA)
- "按我们团队流程推进"

## Core workflow
1. PO -> backlog user stories + acceptance criteria
2. SM -> sprint plan + story points + milestones
3. Architect -> architecture plan + API contracts + field freeze
4. Backend/Frontend -> implementation via CLI (codex/opencode)
5. QA -> unit + functional + black-box gate
6. Architect -> review gate
7. Orchestrator -> delivery summary + user approval + archive

## Execution rules
- Orchestrator (Yueyue) is command center.
- Agents optimize prompts; CLI models execute code.
- Frontend must preload `frontend-design` skill before implementation.
- Critical actions require second confirmation + audit trail.
- Model switching is temporary per current task only.

## Source of truth
- PRD: `content/agent-orchestration/PANEL-PRD-v1.md`
- Team flow: `content/agent-orchestration/TEAM-TASKS-ADAPTER.md`
- Prompt registry: `content/agent-orchestration/PROMPT-REGISTRY.md`
- Prompt packs: `content/agent-orchestration/prompts/*`

## Task manager
Use:
`python3 /root/.openclaw/workspace/skills/team-tasks/scripts/task_manager.py`
with
`TEAM_TASKS_DIR=/root/.openclaw/workspace/content/agent-orchestration/team-tasks-data`

## Reporting format (mandatory)
- 当前进度：...
- 已完成：...
- 下一步：...
- 风险：...

## Delivery gate
Do not mark delivery complete unless:
- QA gate passed (unit + functional + black-box)
- Architect review-gate passed
- user approval received
- archive synced
