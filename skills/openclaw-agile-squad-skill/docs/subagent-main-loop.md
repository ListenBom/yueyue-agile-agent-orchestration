# subagent main loop（主控会话执行）

> 目的：把 `dispatch_queue.jsonl` 的任务真正派发到 `sessions_spawn`，并自动落盘凭证，形成无人值守闭环。

## Loop 单步
1. 原子弹出一条任务：
   - `python3 <project>/kanban/pop_dispatch.py <project_dir>`
2. 若为空 `{}`：结束本轮。
3. 解析 `trace_id/role/instruction/target_doc`。
4. 调用 `sessions_spawn(runtime="subagent", mode="run", cleanup="delete")`。
5. 读取子agent结果：
   - 命中 `[SQUAD_TASK_DONE]` => `emit_credential.sh <project> <trace_id> done`
   - 否则 => `emit_credential.sh <project> <trace_id> rejected <reason>`
6. watcher 自动命中凭证，回调 reducer 推进下一任务。

## 关键约束
- 只允许凭证文件驱动状态机，禁止直接改 sprint 状态。
- 每轮都要写进度广播（callback/reduced 已由现有链路覆盖）。
- 若 `notify_sender.json` 未启用，必须先配置 `NOTIFY_TARGET`。
