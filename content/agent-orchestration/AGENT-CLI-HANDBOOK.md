# Multi-Agent CLI Handbook (v1)

更新时间：2026-02-28
适用范围：玥玥作为总调度，管理 Architect / Backend / Frontend 子Agent。

## 1. 角色与模型映射

- Architect（总架构师）→ codex
- Backend（后端工程师）→ codex
- Frontend（前端工程师）→ gemini
- Orchestrator（玥玥）→ 主会话统筹、派工、质控、提审

## 2. 分支与流程

- main：主分支
- dev：测试/集成分支
- feature/*：各子Agent开发分支

流程：
1) 架构师先出方案与任务拆分
2) 前后端并行开发
3) 架构师做 Code Review
4) 通过后提交到 dev
5) 用户确认后合并到 main

## 3. Superpowers（obra/superpowers）使用要点

来源：
- https://github.com/obra/superpowers

关键价值：
- 把“需求澄清→方案→计划→执行→评审”做成技能驱动工作流
- 强调 TDD、分块计划、子Agent并行、阶段审查

本项目落地策略：
- Architect 任务默认先走 brainstorming + writing-plans 思路
- 执行阶段采用 chunked plan（2~5分钟粒度任务）
- 每个 chunk 完成后必须 review 再进入下一块

## 4. oh-my-opencode 使用要点

来源：
- https://github.com/code-yeongyu/oh-my-opencode

关键价值：
- 多模型编排（按任务类型路由模型）
- 高并行工作模式（ultrawork）
- 面向大规模工程任务的组织化执行

本项目落地策略：
- 前端/设计密集任务优先走 visual-engineering 类任务描述
- 重逻辑/架构任务交给 deep/ultrabrain 类策略（由架构师派发）
- 不直接盲开 ultrawork；先由 Architect 定义任务边界再启动并行

## 5. 前端强制技能

- Frontend agent 启动前必须加载 frontend-design skill
- 安装路径已就绪：
  - ~/.config/opencode/skills/frontend-design/SKILL.md
  - ~/.gemini/skills/frontend-design/SKILL.md
  - ~/.codex/skills/frontend-design/SKILL.md
  - ~/.claude/skills/frontend-design/SKILL.md

## 6. 会话稳定性规则（防中断）

- 每15分钟 watchdog 巡检 gateway + ACPX + 会话活性
- 恢复顺序：轻恢复（重发/steer）→ 中恢复（重拉会话）→ 重恢复（重启gateway）
- 若会话异常，必须对用户做阶段汇报（进度/已完成/下一步/风险）

## 7. 面板字段（实施基线）

必须展示：
1) Agent 角色关系图（含玥玥）
2) 每个 Agent 对话摘要与可接管入口
3) 每个 Agent token/model 消耗
4) 每个 Agent CLI、MCP、skills 加载状态
5) 模型切换控制
6) 健康状态与自动恢复记录

## 8. 今日沉淀（2026-02-28）

- ACPX 已启用并加载
- codex / opencode / claude CLI 已安装并可执行
- frontend-design skill 已分发到 opencode/claude/codex/gemini 四端目录
- 已建立会话watchdog定时巡检任务
- 当前进入“先搭协同面板、后接具体业务需求”阶段
