#!/usr/bin/env python3
import json, sys, time
from pathlib import Path

if len(sys.argv) < 4:
    print('usage: subagent_finalize.py <project_dir> <trace_id> <done|rejected> [detail]', file=sys.stderr)
    sys.exit(2)

project = Path(sys.argv[1])
trace_id = sys.argv[2]
result = sys.argv[3]
detail = sys.argv[4] if len(sys.argv) > 4 else ''
if result not in ('done','rejected'):
    print('result must be done|rejected', file=sys.stderr)
    sys.exit(2)

kanban = project / 'kanban'
req = kanban / 'subagent_dispatch_request.json'
notify_q = kanban / 'notify_queue.jsonl'
needs_spawn = kanban / '.needs_subagent_spawn'
states = kanban / 'states'
states.mkdir(parents=True, exist_ok=True)

payload = {}
if req.exists():
    try:
        payload = json.loads(req.read_text(encoding='utf-8'))
    except Exception:
        payload = {}

if payload.get('trace_id') and payload.get('trace_id') != trace_id:
    print(json.dumps({'status':'trace_mismatch','expected':payload.get('trace_id'),'got':trace_id}, ensure_ascii=False))
    sys.exit(1)

(states / f'{trace_id}.{result}').write_text(detail or str(int(time.time())), encoding='utf-8')

if needs_spawn.exists():
    needs_spawn.unlink()
notify_q.touch(exist_ok=True)
with notify_q.open('a', encoding='utf-8') as f:
    f.write(json.dumps({
        'ts': int(time.time()),
        'stage': 'spawn_finalized',
        'level': 'info' if result=='done' else 'warn',
        'progress': '子agent结果已落凭证',
        'detail': f'trace_id={trace_id} result={result}',
        'credential': f'{trace_id}.{result}'
    }, ensure_ascii=False) + '\n')
payload['status'] = 'finished'
payload['finished_at'] = int(time.time())
payload['result'] = result
if detail:
    payload['detail'] = detail
req.write_text(json.dumps(payload, ensure_ascii=False, indent=2), encoding='utf-8')
print(json.dumps({'status':'credential_emitted','trace_id':trace_id,'result':result}, ensure_ascii=False))
