# Frontend V1 Bootstrap - File List

更新时间：2026-03-01
范围：`apps/panel-frontend` 初始骨架 + A/B/C/D 路由占位 + 布局与组件占位。

## 新增文件

- `apps/panel-frontend/package.json`
  - Vite 工程脚本（`dev/build/preview`）与 Node 版本约束。
- `apps/panel-frontend/index.html`
  - 应用挂载入口与字体加载。
- `apps/panel-frontend/src/main.js`
  - 单页壳布局、A/B/C/D 路由占位、状态卡与 Agent 卡、二次确认弹窗、审计事件上报占位。
- `apps/panel-frontend/src/styles.css`
  - 简洁控制台风设计 tokens（颜色/排版/间距/阴影）与响应式布局样式。
- `apps/panel-frontend/README.md`
  - 启动、构建、路由与占位能力说明。

## 路由映射

- A `Dashboard` -> `/dashboard`
- B `Agents` -> `/agents`
- C `Agent Detail` -> `/agent-detail`
- D `Workflow & Review` -> `/workflow`

## 占位组件覆盖

- 顶栏、侧栏、主内容区布局壳
- 状态 Tag（`idle/running/blocked/paused`）
- 状态卡、Token 统计卡、Agent 列表卡
- 二次确认弹窗
- 审计事件上报占位（`reportAuditEvent`）
