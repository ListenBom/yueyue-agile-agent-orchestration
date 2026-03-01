# Multi-Agent 协同面板 V1 技术方案（Architect）

更新时间：2026-02-28
来源：`content/agent-orchestration/PANEL-PRD-v1.md`
适用版本：V1（A/B/C/D）

## 1. 目标与边界

### 1.1 V1 目标
- 在单一面板内完成 A/B/C/D 四页可用交付。
- 明确展示 Orchestrator（玥玥）与 Architect/Backend/Frontend 的协作关系与实时状态。
- 支持提示词全链路追踪：系统提示词、任务提示词、功能标签、结果质量、优化历史。
- 支持模型切换并可对比切换前后 token 消耗。
- 显示任务门禁与架构评审链路（需求→方案→开发→review→提审）。

### 1.2 V1 非目标
- 不包含 E 页面（审计与恢复一键化）完整能力，仅保留基础事件记录字段。
- 不做复杂权限系统（仅预留 `operatorRole` 字段）。
- 不做跨项目多租户（仅单项目 `projectId=multi-agent-dev`）。

## 2. 信息架构（IA）

### 2.1 顶层导航
- A `Dashboard`：全局态势、风险、消耗、进度。
- B `Agents`：Agent 卡片列表与健康态。
- C `Agent Detail`：单 Agent 深度信息、介入操作、提示词追踪。
- D `Workflow & Review`：研发链路、门禁结果、架构评审结论。

### 2.2 关键关系
- 主实体：`Agent`、`Prompt`、`Task`、`TaskStageRecord`、`TokenUsageRecord`、`ReviewRecord`、`RiskAlert`。
- 关系：
  - `Agent 1:N Prompt`（系统/任务/历史版本）
  - `Task 1:N TaskStageRecord`（阶段推进）
  - `Task 1:N ReviewRecord`（架构评审/退回）
  - `Agent 1:N TokenUsageRecord`（按模型统计）
  - `Agent 1:N RiskAlert`（心跳异常、门禁失败、阻塞）

### 2.3 状态机（V1）
- Agent 状态：`idle | running | blocked | paused`。
- 任务阶段：`requirement -> solution -> development -> review -> submit`。
- 评审结论：`approved | changes_requested | rejected`。

## 3. 数据模型（JSON）

```json
{
  "project": {
    "projectId": "multi-agent-dev",
    "name": "Multi-Agent Panel",
    "sprint": {
      "sprintId": "SPR-2026-W09",
      "name": "V1 Delivery Sprint",
      "progress": 0.62
    }
  },
  "agents": [
    {
      "agentId": "architect-codex",
      "role": "architect",
      "owner": "yueyue",
      "model": {
        "default": "codex",
        "current": "codex",
        "overrideActive": false,
        "overrideReason": null
      },
      "status": "running",
      "heartbeat": {
        "lastSeenAt": "2026-02-28T22:30:00+08:00",
        "latencyMs": 420,
        "health": "ok"
      },
      "runtime": {
        "cli": "codex",
        "skills": ["frontend-design"],
        "mcps": ["xiaohongshu-mcp"],
        "sessionId": "sess_arch_001"
      },
      "currentTaskId": "TASK-101"
    }
  ],
  "prompts": [
    {
      "promptId": "P-ARCH-001",
      "agentId": "architect-codex",
      "type": "system",
      "functionTag": "需求澄清与方案拆解",
      "version": "v1",
      "content": "你是系统架构师...",
      "constraints": ["先澄清后派工", "输出边界与风险"],
      "outputFormat": "目标/边界/风险/待确认/分阶段方案",
      "quality": {
        "lastResult": "success",
        "score": 0.9,
        "issueTags": []
      },
      "optimizationHistory": [
        {
          "version": "v1",
          "changedAt": "2026-02-28T21:49:00+08:00",
          "changeNote": "新增先沟通后派工约束"
        }
      ]
    }
  ],
  "tasks": [
    {
      "taskId": "TASK-101",
      "title": "协同面板V1技术方案",
      "stage": "solution",
      "assigneeAgentId": "architect-codex",
      "dependsOn": [],
      "createdAt": "2026-02-28T22:00:00+08:00",
      "updatedAt": "2026-02-28T22:20:00+08:00"
    }
  ],
  "taskStageRecords": [
    {
      "recordId": "TSR-001",
      "taskId": "TASK-101",
      "from": "requirement",
      "to": "solution",
      "changedBy": "yueyue",
      "changedAt": "2026-02-28T22:10:00+08:00",
      "note": "需求细节已对齐"
    }
  ],
  "tokenUsage": [
    {
      "id": "TOK-001",
      "agentId": "architect-codex",
      "model": "codex",
      "inputTokens": 5200,
      "outputTokens": 1800,
      "costUsd": 0.12,
      "timestamp": "2026-02-28T22:25:00+08:00",
      "taskId": "TASK-101"
    }
  ],
  "reviewRecords": [
    {
      "reviewId": "REV-001",
      "taskId": "TASK-201",
      "reviewerAgentId": "architect-codex",
      "result": "changes_requested",
      "reason": "缺少黑盒测试结果",
      "gates": {
        "unit": "passed",
        "functional": "passed",
        "blackbox": "failed"
      },
      "createdAt": "2026-02-28T22:15:00+08:00"
    }
  ],
  "riskAlerts": [
    {
      "alertId": "RA-001",
      "severity": "high",
      "type": "heartbeat_timeout",
      "agentId": "frontend-gemini",
      "message": "心跳超过 90s 未更新",
      "createdAt": "2026-02-28T22:18:00+08:00",
      "resolved": false
    }
  ]
}
```

## 4. API 清单（V1）

### 4.1 Dashboard（A）
- `GET /api/v1/overview`
  - 返回：全局状态、今日 token 汇总、Sprint 进度、风险摘要、关系图节点摘要。
- `GET /api/v1/token-usage/summary?date=2026-02-28`
  - 返回：按模型/按角色聚合的 token 与成本。
- `GET /api/v1/alerts?status=open`
  - 返回：未解决风险告警。

### 4.2 Agents 列表（B）
- `GET /api/v1/agents`
  - 返回：角色、模型、当前任务、心跳、token、CLI、skills、MCP、状态。
- `GET /api/v1/agents/{agentId}/heartbeat`
  - 返回：最新健康探针。

### 4.3 Agent 详情（C）
- `GET /api/v1/agents/{agentId}`
- `GET /api/v1/agents/{agentId}/conversation-summary?limit=20`
- `GET /api/v1/agents/{agentId}/prompts`
- `GET /api/v1/agents/{agentId}/token-usage?range=today`
- `POST /api/v1/agents/{agentId}/actions`
  - body: `{ "action": "append_instruction|pause|resume|retry", "payload": {} }`
- `POST /api/v1/agents/{agentId}/model-switch`
  - body: `{ "mode": "temporary|default", "targetModel": "codex|gemini", "reason": "..." }`

### 4.4 任务与评审（D）
- `GET /api/v1/tasks?stage=requirement,solution,development,review,submit`
- `GET /api/v1/tasks/{taskId}/timeline`
- `GET /api/v1/reviews?taskId={taskId}`
- `POST /api/v1/reviews`
  - body: 评审结论、退回原因、门禁结果。
- `GET /api/v1/branches/strategy`
  - 返回：`main/dev/feature/*` 策略说明和当前映射。

### 4.5 实时通道（可选，Demo 推荐）
- `GET /api/v1/events/stream`（SSE）
  - 事件：`agent.status.changed`、`token.usage.updated`、`review.created`、`alert.created`。

## 5. 页面 A/B/C/D 字段映射

## A. Dashboard
| 页面区块 | 字段 | 来源模型 | API |
|---|---|---|---|
| Agent关系图 | `agentId, role, status, owner` | `agents[]` | `GET /overview` |
| 全局状态 | `globalStatus` | 聚合字段 | `GET /overview` |
| 今日 token 总览 | `byModel[], byRole[], totalCostUsd` | `tokenUsage[]` 聚合 | `GET /token-usage/summary` |
| Sprint进度 | `sprintId, name, progress` | `project.sprint` | `GET /overview` |
| 风险告警摘要 | `severity, type, count` | `riskAlerts[]` 聚合 | `GET /alerts` |

## B. Agent 列表
| 页面区块 | 字段 | 来源模型 | API |
|---|---|---|---|
| Agent卡片基础 | `agentId, role, model.current, status` | `agents[]` | `GET /agents` |
| 当前任务 | `currentTaskId, taskTitle, stage` | `agents[] + tasks[]` | `GET /agents` |
| 心跳 | `lastSeenAt, latencyMs, health` | `agents[].heartbeat` | `GET /agents` |
| token | `todayInput, todayOutput, todayCost` | `tokenUsage[]` 聚合 | `GET /agents` |
| 运行时信息 | `cli, skills[], mcps[]` | `agents[].runtime` | `GET /agents` |

## C. Agent 详情
| 页面区块 | 字段 | 来源模型 | API |
|---|---|---|---|
| 对话流摘要 | `summaryItems[]` | 会话摘要表 | `GET /agents/{id}/conversation-summary` |
| 介入操作 | `action, operator, createdAt, result` | action log | `POST /agents/{id}/actions` |
| 模型切换 | `defaultModel, currentModel, overrideActive, reason` | `agents[].model` | `GET/POST /agents/{id}/model-switch` |
| CLI/MCP/Skills | `cli, mcps[], skills[]` | `agents[].runtime` | `GET /agents/{id}` |
| token明细 | `timestamp, model, inputTokens, outputTokens, costUsd` | `tokenUsage[]` | `GET /agents/{id}/token-usage` |
| 提示词信息 | `promptId, type, functionTag, version, quality, optimizationHistory` | `prompts[]` | `GET /agents/{id}/prompts` |

## D. 任务与评审
| 页面区块 | 字段 | 来源模型 | API |
|---|---|---|---|
| 链路看板 | `taskId, title, stage, assigneeAgentId` | `tasks[]` | `GET /tasks` |
| 分支策略 | `main/dev/featureRule` | branch policy | `GET /branches/strategy` |
| 测试门禁 | `unit, functional, blackbox` | `reviewRecords[].gates` | `GET /reviews` |
| 架构评审结论 | `result, reason, reviewer, createdAt` | `reviewRecords[]` | `GET /reviews` |
| 退回原因追踪 | `changesRequestedReason, latestRetry` | `reviewRecords[] + tasks[]` | `GET /tasks/{id}/timeline` |

## 6. 明日 Demo 最小范围（MVP）

### 6.1 Demo 目标
- 在同一前端应用中跑通 A/B/C/D 四页静态+动态混合展示。
- 后端提供最小可用 API（可先内存态/JSON 文件驱动）。
- 满足 V1 验收的 5 项可见性要求。

### 6.2 最小实现清单
- 数据侧
  - 准备 `mock-data.json`（至少 3 个 agent、5 条 prompt、6 条 task、3 条 review、5 条风险）。
- API 侧
  - 必做：`/overview`、`/agents`、`/agents/{id}/prompts`、`/agents/{id}/token-usage`、`/tasks`、`/reviews`。
  - 可选：`/events/stream`（无则前端 10s 轮询）。
- 页面侧
  - A：关系图可先用简化节点图（非力导向）。
  - B：卡片列表必须展示 status/heartbeat/token/skills/mcp。
  - C：必须有“提示词信息”完整表格和“模型切换”按钮（可 mock 成功）。
  - D：必须有阶段链路 + 门禁矩阵 + 架构评审结论。

### 6.3 Demo 验收口径（明日）
- 能从 A 点击到 B/C/D，数据联动一致。
- 能在 C 页面看到“系统提示词 + 任务提示词 + 优化历史 + 质量记录”。
- 触发一次模型切换后，token 明细出现切换前后两条记录。
- D 页面可看到至少一条 `changes_requested` 及退回原因。

### 6.4 风险与兜底
- 若实时流未完成：用轮询替代，不影响 Demo。
- 若真实 token 成本未接通：先展示 token 数量与估算成本。
- 若对话摘要尚无结构化源：先用最近消息截断摘要，后续替换为摘要服务。

## 7. 实施顺序建议（1 天）
- 09:30-11:00：定义 DTO + mock-data + 6 个核心 API。
- 11:00-14:00：完成 A/B 页面。
- 14:00-17:00：完成 C 页面（提示词+模型切换）。
- 17:00-19:00：完成 D 页面（链路+门禁+评审）。
- 19:00-20:00：联调与演示脚本。
