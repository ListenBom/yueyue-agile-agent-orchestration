# Subagent Loop Quickstart

1. 初始化项目（默认 subagent 模式）
2. 首任务入队（dispatch_queue.jsonl）
3. 主控会话循环执行：
   - `python3 kanban/subagent_orchestrate_once.py <project_dir>`（原子出队并生成 pending dispatch request）
   - sessions_spawn 派发子agent
   - `python3 kanban/subagent_finalize.py <project_dir> <trace_id> done|rejected [detail]`
4. watcher/reducer 自动推进到下一个任务
