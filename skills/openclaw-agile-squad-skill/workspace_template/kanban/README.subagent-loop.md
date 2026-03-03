# Subagent Loop Quickstart

1. 初始化项目（默认 subagent 模式）
2. 首任务入队（dispatch_queue.jsonl）
3. 主控会话循环执行：
   - `python3 kanban/pop_dispatch.py <project_dir>`
   - sessions_spawn 派发子agent
   - `kanban/emit_credential.sh <project_dir> <trace_id> done|rejected`
4. watcher/reducer 自动推进到下一个任务


## Ops
- 清档重跑：`kanban/reset_kanban.sh <project_dir>`
- 推送启用：初始化前设置 `NOTIFY_TARGET=telegram:<chat_id>`
