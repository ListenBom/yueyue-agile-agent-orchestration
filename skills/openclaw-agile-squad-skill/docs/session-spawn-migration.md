# agile-squad 子agent化迁移说明（sessions_spawn）

## 目标
将原 `dispatcher.sh -> opencode_wrapper.py` 的进程式派发迁移为 OpenClaw 原生 `sessions_spawn` 子agent派发。

## 现状与问题
- 现状：角色执行由本机进程完成，不是 OpenClaw 会话子agent。
- 问题：
  1. 会话可观测性弱（无独立会话上下文）
  2. 难以统一治理（重试、中断、回执）
  3. 与“敏捷多角色子agent协同”的产品定义不一致

## 目标架构（V1）
1. 主控负责状态机（watcher/master_action 保留）
2. 任务派发改为 `sessions_spawn(runtime=subagent, mode=run, cleanup=delete)`（跑完自动销毁子agent会话）
3. 每个任务完成后回传标准回执：`DONE:<trace_id>` / `REJECTED:<trace_id>`
4. 回执写入 `kanban/states/<trace_id>.done|rejected`，继续复用原 watcher/reducer

## 为什么 V1 先用 mode=run
当前环境未启用 thread-bound subagent spawning hook，`mode=session` 受限；先以 `mode=run` 落地可用闭环，再升级 persistent 会话。

## V1 角色映射
- T1 -> Architect 子agent
- T2 -> Backend_light 子agent
- T3 -> QA 子agent

## 验收标准
- 至少 1 次任务由 `sessions_spawn` 创建子agent执行（有 childSessionKey/runId）
- 子agent产出文件后主控能消费凭证并推进状态机
- 全量推送链路仍可工作（notify_queue -> sender）
