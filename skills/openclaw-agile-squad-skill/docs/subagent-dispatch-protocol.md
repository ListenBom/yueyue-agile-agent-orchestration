# subagent dispatch protocol (agile-squad)

## 目标
在 `EXECUTOR_MODE=subagent` 下，主控从 `kanban/dispatch_queue.jsonl` 读取任务，使用 OpenClaw `sessions_spawn` 派发子agent执行，并将结果回写为凭证文件给 watcher 消费。

## 调度流程（主控）
1. 读取队首任务：`trace_id / role / instruction / target_doc`
2. 选择角色 prompt（`prompts/*.md`）并拼接任务指令
3. 调用 `sessions_spawn(runtime="subagent", mode="run", cleanup="delete")`
4. 解析结果：
   - 包含 `[SQUAD_TASK_DONE]` -> 写 `kanban/states/<trace_id>.done`
   - 包含 `[SQUAD_TASK_REJECTED]` 或超时/异常 -> 写 `kanban/states/<trace_id>.rejected`
5. watcher 命中凭证后回调 `master_action.sh`，推进状态机并广播

## 结果判定（SSOT）
- 真相源仅为：`kanban/states/*.done|*.rejected`
- 禁止直接改 sprint task 状态绕过 reducer

## 广播要求
每次调度至少写一条到：
- `kanban/broadcasts.jsonl`
- `kanban/notify_queue.jsonl`

字段建议：
- `current_progress`
- `completed`
- `next_step`
- `risk`
- `trace_id`

## 回退策略
仅当 `sessions_spawn` 不可用时，显式切换：`EXECUTOR_MODE=process` 启用 legacy dispatcher。
