# backend-v1-bootstrap

## 任务结果

已完成 `apps/panel-backend` 最小可运行 Node + Express 骨架，包含：

- `GET /health` 健康检查
- `/api/agents` 占位路由（GET/POST）
- `/api/tasks` 占位路由（GET/POST）
- `/api/audit` 占位路由（GET/POST）
- `/api/*` 统一审计中间件（请求 ID、方法、路径、状态码、耗时、时间戳）
- `README.md`（启动命令与目录说明）

## 本地验证

执行：

```bash
cd apps/panel-backend
npm install
node src/server.js
```

抽样接口验证：

- `GET /health` 返回 `status: ok`
- `GET /api/agents`、`GET /api/tasks`、`GET /api/audit` 返回占位响应
- 控制台输出 `[audit]` 日志，响应头包含 `x-request-id`

## 文件清单

- `apps/panel-backend/.gitignore`
- `apps/panel-backend/package.json`
- `apps/panel-backend/package-lock.json`
- `apps/panel-backend/README.md`
- `apps/panel-backend/src/server.js`
- `apps/panel-backend/src/app.js`
- `apps/panel-backend/src/middleware/audit.js`
- `apps/panel-backend/src/routes/agents.js`
- `apps/panel-backend/src/routes/tasks.js`
- `apps/panel-backend/src/routes/audit.js`
