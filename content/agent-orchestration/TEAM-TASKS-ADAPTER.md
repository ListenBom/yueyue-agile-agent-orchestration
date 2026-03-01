# Team-Tasks Adapter（Yueyue Agile Flow）

更新时间：2026-03-01

## 已安装
- 技能路径：`skills/team-tasks/`
- 脚本：`skills/team-tasks/scripts/task_manager.py`
- 数据目录（已切换到工作区）：`content/agent-orchestration/team-tasks-data/`

## 我们的角色映射（方案A）
- orchestrator-agent（玥玥，主调度）
- product-agent（PO）
- scrum-master-agent（SM）
- architect-agent（架构师，CLI可用）
- backend-agent（后端，CLI可用）
- frontend-agent（前端，CLI可用，必须 frontend-design）
- qa-agent（测试）

## CLI 权限边界
仅以下角色执行CLI：
- architect-agent: codex/opencode
- backend-agent: codex/opencode
- frontend-agent: opencode（优先）/codex/gemini-cli

其余角色只做流程、验收、质量门禁，不直接跑CLI。

## DAG 模板（已落地）
项目：`panel-v1`
链路：
1. backlog (product)
2. sprint-plan (sm)
3. arch-plan (architect)
4. backend-impl (backend) || frontend-impl (frontend,并行)
5. qa-test (qa)
6. review-gate (architect)
7. delivery (orchestrator)

## 派工方式（新规则）
- Agent 负责提示词优化与技能选择
- 具体实现由 CLI 内模型执行
- 每阶段必须写回：task output + 审计日志 + 提示词版本

## 归档要求
- 所有提示词：`content/agent-orchestration/prompts/*`
- 所有阶段输出：`content/agent-orchestration/outputs/*`
- 每日通过 `memory-archive-sync.sh` 推送 GitHub
