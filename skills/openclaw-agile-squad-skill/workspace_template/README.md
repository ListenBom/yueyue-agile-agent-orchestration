# Agile Squad Project Template

## 目录规范（v2）

- `constitution.md`：全局约束
- `docs/`：需求、架构、验收文档
- `src/`：业务代码
- `tests/`：测试脚本
- `kanban/`：状态机与调度层
  - `sprints/`：迭代任务清单
  - `states/`：`.done/.rejected` 凭证（SSOT）
  - `broadcasts.jsonl`：进度广播日志
  - `events.jsonl`：watcher 事件
  - `master_decisions.jsonl`：主控决策记录
- `logs/`：agent 执行日志
- `artifacts/`：交付产物（可选）

## 升级分流规则

当任务 rejected 超过 `max_retry`：
1. 固定写入 `.needs_human_decision`
2. 固定写入 `broadcasts.jsonl`
3. `on_escalate` 决定后续动作：
   - `notify_and_wait`（默认）：等待主控/用户决策
   - `auto_retry_with_patch`：自动执行一次升级重试
