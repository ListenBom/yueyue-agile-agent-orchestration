#!/usr/bin/env python3
import json, sys
from pathlib import Path

if len(sys.argv) < 2:
    print('usage: build_subagent_task.py <project_dir>', file=sys.stderr)
    sys.exit(2)

project = Path(sys.argv[1])
req = project / 'kanban' / 'subagent_dispatch_request.json'
if not req.exists():
    print('')
    sys.exit(0)

r = json.loads(req.read_text(encoding='utf-8'))
if r.get('status') != 'pending':
    print('')
    sys.exit(0)

trace_id = r.get('trace_id','')
role = r.get('role','')
instruction = r.get('instruction','')
target_doc = r.get('target_doc','')
project_dir = str(project)

role_label = {
    'architect': 'Architect',
    'backend_light': 'Backend_light',
    'backend': 'Backend',
    'frontend': 'Frontend',
    'qa': 'QA'
}.get(role, role or 'Worker')

task = f'''[agile-squad auto] 你是 {role_label} 子agent。
项目目录：{project_dir}
trace_id: {trace_id}
目标文档：{target_doc}
任务：{instruction}

硬约束：
1) 必须在项目目录内落真实文件，禁止只给口头建议。
2) 若是 QA，必须执行真实命令并给出结果证据。
3) 完成后最后一行输出 [SQUAD_TASK_DONE]；失败输出 [SQUAD_TASK_REJECTED]。'''

print(task)
