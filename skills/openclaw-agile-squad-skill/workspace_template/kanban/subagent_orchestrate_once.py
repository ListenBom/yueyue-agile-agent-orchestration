#!/usr/bin/env python3
import json, sys, time, fcntl
from pathlib import Path

if len(sys.argv) < 2:
    print('usage: subagent_orchestrate_once.py <project_dir>', file=sys.stderr)
    sys.exit(2)

project = Path(sys.argv[1])
kanban = project / 'kanban'
queue = kanban / 'dispatch_queue.jsonl'
req = kanban / 'subagent_dispatch_request.json'
state = kanban / '.subagent_dispatch_state.json'
lock = kanban / '.subagent_dispatch.lock'
notify_q = kanban / 'notify_queue.jsonl'
needs_spawn = kanban / '.needs_subagent_spawn'
kanban.mkdir(parents=True, exist_ok=True)
queue.touch(exist_ok=True)
notify_q.touch(exist_ok=True)

# only one pending dispatch request at a time
if req.exists():
    try:
        r = json.loads(req.read_text(encoding='utf-8'))
        if r.get('status') == 'pending':
            print(json.dumps({'status':'pending_request_exists','trace_id':r.get('trace_id')}, ensure_ascii=False))
            sys.exit(0)
    except Exception:
        pass

with lock.open('w') as lf:
    fcntl.flock(lf, fcntl.LOCK_EX)
    lines = queue.read_text(encoding='utf-8').splitlines()
    if not lines:
        print(json.dumps({'status':'idle'}, ensure_ascii=False))
        sys.exit(0)
    first = lines[0]
    rest = lines[1:]
    queue.write_text(('\n'.join(rest) + ('\n' if rest else '')), encoding='utf-8')

entry = json.loads(first)
obj = {
    'status': 'pending',
    'created_at': int(time.time()),
    'trace_id': entry.get('trace_id',''),
    'role': entry.get('role',''),
    'instruction': entry.get('instruction',''),
    'target_doc': entry.get('target_doc',''),
    'dispatch_entry': entry
}
req.write_text(json.dumps(obj, ensure_ascii=False, indent=2), encoding='utf-8')
state.write_text(json.dumps({'last_trace_id': obj['trace_id'], 'updated_at': int(time.time())}, ensure_ascii=False), encoding='utf-8')

needs_spawn.write_text(obj['trace_id'], encoding='utf-8')
with notify_q.open('a', encoding='utf-8') as f:
    f.write(json.dumps({
        'ts': int(time.time()),
        'stage': 'spawn_pending',
        'level': 'info',
        'progress': '子agent派发请求已就绪',
        'detail': f"trace_id={obj['trace_id']} role={obj.get('role','')}",
        'credential': ''
    }, ensure_ascii=False) + '\n')
print(json.dumps({'status':'ready','trace_id':obj['trace_id'],'role':obj['role']}, ensure_ascii=False))
