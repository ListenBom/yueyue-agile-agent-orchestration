# CLI Orchestration Runbook (Agent Drives CLI)

## Core Principle
- 主Agent（玥玥）负责调度。
- 三个子Agent负责“提示词与技能优化”。
- 具体代码与实现由各自 CLI 内模型执行。

## Role Mapping
- Architect-agent -> codex CLI
- Backend-agent -> codex CLI
- Frontend-agent -> opencode CLI (+ frontend-design skill)

## Workflow
1. 主Agent收需求，拆解目标与验收标准。
2. Architect-agent先产出“架构提示词包”。
3. Backend-agent/Frontend-agent分别产出“实现提示词包”。
4. 主Agent将提示词包投递给对应CLI执行。
5. 产物回收后由 Architect-agent做review提示词，再由 codex CLI执行review。
6. 主Agent汇总并提审给用户确认。

## Prompt Artifacts (must persist)
- content/agent-orchestration/prompts/architect/*.md
- content/agent-orchestration/prompts/backend/*.md
- content/agent-orchestration/prompts/frontend/*.md
- content/agent-orchestration/prompts/review/*.md

## Daily Persistence
- 每日归档到 GitHub
- 每条提示词记录用途、版本、结果、改进点

## Guardrails
- Frontend任务必须先声明加载 frontend-design skill。
- 所有关键动作必须二次确认 + 审计记录。
- 模型切换仅当前任务临时生效。
