---
name: agile-squad
description: Run a traceable multi-agent agile workflow (Master/Architect/Backend/Frontend/QA) with kanban state credentials and per-project isolated workspace bootstrapping. Use when users ask to start agile projects, execute kanban pipelines, or run role-based software delivery orchestration.
---

# Agile Squad (敏捷特种部队)

## 🎯 技能包描述
将 OpenClaw 转变为全自动、带链路追踪和状态机隔离的软件兵工厂。支持多项目物理隔离。

> 2026-03-03 起：默认编排目标为 **sessions_spawn 子agent流**。
> 注意：旧版 `dispatcher + opencode_wrapper` 仍保留为兼容回退，不应作为默认执行层。

## 🚀 触发条件
当用户输入 "启动敏捷项目"、"执行看板" 等指令时触发。

## 🧠 主控系统指令 (System Prompt)
请严格读取 `prompts/master_workflow.md`。
【绝对红线】：接收到新项目时，**必须首先在工作区内创建一个以项目名命名的独立目录（如 `workspace/电子宠物/`）**。然后将技能包内 `workspace_template/` 下的所有内容拷贝到该独立目录中。你后续所有的拉起子智能体、轮询凭证、更新 Kanban，都**必须**在该独立子目录内完成！

## 🔭 常驻 Watcher 强约束（新增）
1. 启动项目后，必须先启动 watcher，再允许派发 T1。
2. watcher 未运行（`kanban/.watcher.pid` 不存在或进程失活）时，禁止继续调度。
3. 凭证状态以 `kanban/states/*.done|*.rejected` 为唯一真相源（SSOT）。
4. 所有命中事件必须写入 `kanban/events.jsonl`，并进行进度广播（`kanban/broadcasts.jsonl` + `kanban/notify_queue.jsonl` 双写）。
5. watcher 只负责探测与通知，**不做状态机决策**；决策必须在主控回调中执行（`kanban/master_action.sh`）。
6. `master_action.sh` 必须保持通用：从 `kanban/sprints/*.json` 与 `kanban/action_rules.json` 读取规则，禁止写死项目名/任务ID/业务指令。

## 🚀 项目初始化（默认流程）
- `scripts/init_project.sh <project_name> [workspace_dir] [watcher_interval] [dispatcher_interval]`
- 该命令默认会：创建独立项目目录、拷贝模板、清理同项目残留进程（单实例归一化）、启动 watcher、启动 notify bridge、启动 notify sender。
- 默认 `EXECUTOR_MODE=subagent`（不自动拉起 legacy dispatcher）。
- 如需兼容旧链路，显式指定：`EXECUTOR_MODE=process scripts/init_project.sh ...`。
- 全量推送需要配置 `NOTIFY_TARGET`（例如 `telegram:8185406461`）；未配置会显式标记 `.notify_misconfigured` 并禁用外发。

## 🛠 Watcher 脚本
- 启动：`scripts/start_watcher.sh <project_dir> [interval_sec] [master_callback]`
- 停止：`scripts/stop_watcher.sh <project_dir>`
- 循环：`scripts/watcher_loop.sh <project_dir> [interval_sec] [master_callback]`
- 主控回调默认：`scripts/master_callback.sh`（会触发项目内 `kanban/master_action.sh`）

## 🤖 子agent执行层（默认）
- 主控读取 `kanban/dispatch_queue.jsonl` 后，必须用 `sessions_spawn(runtime="subagent", mode="run")` 派发角色任务。
- 可用 `kanban/pop_dispatch.py <project_dir>` 原子弹出队首任务。
- 子agent完成后必须回写凭证：`kanban/emit_credential.sh <project_dir> <trace_id> done|rejected`。
- watcher 负责命中凭证并触发 reducer，形成闭环。
- 细则见：`docs/subagent-main-loop.md`。

### 🚫 主Agent越权禁令（强制）
1. 主Agent不得直接代做角色任务（Architect/Backend/Frontend/QA），包括但不限于：直接实现业务文件、直接写测试结论、直接伪造完成状态。
2. 主Agent唯一职责：调度、状态机推进、风险判断、对外汇报。
3. 角色产出必须来自子agent真实执行，并通过凭证（`kanban/states/*.done|*.rejected`）驱动状态迁移。

### 🧭 子Agent异常回传后的主控决策规则（强制）
当收到子agent失败、阻塞、质量不达标等反馈时，主Agent必须先做分级决策，再执行：
- **S1（可静默修复）**：低风险、可逆、无需求变更、无对外承诺影响（如格式修正、命令补跑、路径修正）。主Agent可静默处理并记录事件。
- **S2（需用户确认）**：涉及需求变更、架构方向变化、时间/成本显著变化、数据/安全风险、外部发布影响。主Agent必须先报告用户，等待决策。
- **S3（立即上报）**：不可逆风险、潜在数据破坏、权限/安全边界触发。主Agent必须立即上报并暂停自动推进。
- 所有决策都要写入 `kanban/master_decisions.jsonl`，保证可追踪审计。

### 🔔 通知行为说明（当前默认）
- 若未配置 `NOTIFY_TARGET`，系统只写本地广播与通知队列（`broadcasts.jsonl` / `notify_queue.jsonl`），不外发到 Telegram/其他渠道。
- 这属于显式降级行为，不影响状态机运行。需要外发时再配置 `NOTIFY_TARGET`。

## 🚚 Dispatcher 脚本（兼容回退）
- 启动：`scripts/start_dispatcher.sh <project_dir> [interval_sec] [wrapper_path]`
- 停止：`scripts/stop_dispatcher.sh <project_dir>`
- 执行器：`kanban/dispatcher.sh`（消费 `dispatch_queue.jsonl`，调用 wrapper 执行任务）
- 仅在无法使用 `sessions_spawn` 时临时启用。
