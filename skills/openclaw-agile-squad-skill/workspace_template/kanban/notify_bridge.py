#!/usr/bin/env python3
import json, os, time, fcntl, subprocess, sys
from pathlib import Path

PROJECT_DIR = Path(sys.argv[1]) if len(sys.argv) > 1 else None
if not PROJECT_DIR:
    print('usage: notify_bridge.py <project_dir> [loop_sec]')
    sys.exit(1)
LOOP_SEC = float(sys.argv[2]) if len(sys.argv) > 2 else 2.0
KANBAN = PROJECT_DIR / 'kanban'
QUEUE = KANBAN / 'notify_queue.jsonl'
STATE = KANBAN / '.notify_bridge_state.json'
DELIVERY = KANBAN / 'notify_delivery.jsonl'
DEAD = KANBAN / 'notify_deadletter.jsonl'
LOG = KANBAN / 'notify_bridge.log'
LOCK = KANBAN / '.notify_bridge.lock'
TRANSPORT = KANBAN / 'notify_transport.sh'
MAX_RETRY = 5

KANBAN.mkdir(parents=True, exist_ok=True)
for p in [QUEUE, DELIVERY, DEAD, LOG]:
    p.touch(exist_ok=True)


def load_state():
    if not STATE.exists():
        return {'cursor': 0, 'line': 0}
    try:
        return json.loads(STATE.read_text())
    except Exception:
        return {'cursor': 0, 'line': 0}


def save_state(s):
    STATE.write_text(json.dumps(s, ensure_ascii=False))


def append_jsonl(path: Path, obj: dict):
    with path.open('a', encoding='utf-8') as f:
        f.write(json.dumps(obj, ensure_ascii=False) + '\n')


def log(msg):
    ts = time.strftime('%Y-%m-%dT%H:%M:%S%z')
    with LOG.open('a', encoding='utf-8') as f:
        f.write(f'[{ts}] {msg}\n')


def call_transport(evt: dict):
    if not TRANSPORT.exists():
        return False, 'transport_missing'
    payload = json.dumps(evt, ensure_ascii=False)
    try:
        r = subprocess.run([str(TRANSPORT), str(PROJECT_DIR), payload], capture_output=True, text=True, timeout=20)
        ok = (r.returncode == 0)
        detail = (r.stdout + r.stderr).strip()[:500]
        return ok, detail
    except Exception as e:
        return False, str(e)


def process_pending(lines):
    now = int(time.time())
    for raw in lines:
        if not raw.strip():
            continue
        rec = json.loads(raw)
        if rec.get('status') in ('sent', 'dead'):
            continue
        if rec.get('next_retry_at', 0) > now:
            continue
        evt = rec.get('event', {})
        ok, detail = call_transport(evt)
        rec['attempt'] = rec.get('attempt', 0) + 1
        rec['last_detail'] = detail
        rec['updated_at'] = now
        if ok:
            rec['status'] = 'sent'
        else:
            if rec['attempt'] >= MAX_RETRY:
                rec['status'] = 'dead'
                append_jsonl(DEAD, rec)
            else:
                rec['status'] = 'pending'
                backoff = min(60, 2 ** rec['attempt'])
                rec['next_retry_at'] = now + backoff
        yield rec


with LOCK.open('w') as lf:
    try:
        fcntl.flock(lf, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        print('notify bridge already running')
        sys.exit(0)

    log('bridge started')
    while True:
        state = load_state()
        cursor = state.get('cursor', 0)

        # 1) ingest new queue lines into delivery file
        with QUEUE.open('r', encoding='utf-8') as qf:
            qf.seek(cursor)
            new = qf.readlines()
            new_cursor = qf.tell()
        if new:
            now = int(time.time())
            for ln in new:
                if not ln.strip():
                    continue
                evt = json.loads(ln)
                rec = {
                    'id': f"{evt.get('ts','')}-{evt.get('stage','')}-{evt.get('credential','')}",
                    'status': 'pending',
                    'attempt': 0,
                    'next_retry_at': now,
                    'event': evt,
                    'created_at': now,
                    'updated_at': now,
                }
                append_jsonl(DELIVERY, rec)
            state['cursor'] = new_cursor
            save_state(state)
            log(f'ingested={len(new)}')

        # 2) replay delivery queue and rewrite compactly
        with DELIVERY.open('r', encoding='utf-8') as df:
            lines = df.readlines()
        updated = list(process_pending(lines)) if lines else []
        with DELIVERY.open('w', encoding='utf-8') as df:
            for rec in updated:
                df.write(json.dumps(rec, ensure_ascii=False) + '\n')
        
        time.sleep(LOOP_SEC)
