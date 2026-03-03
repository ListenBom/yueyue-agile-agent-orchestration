#!/usr/bin/env python3
import json, time, subprocess, fcntl, sys
from pathlib import Path

PROJECT_DIR = Path(sys.argv[1]) if len(sys.argv) > 1 else None
LOOP_SEC = float(sys.argv[2]) if len(sys.argv) > 2 else 2.0
if not PROJECT_DIR:
    print('usage: notify_sender.py <project_dir> [loop_sec]')
    sys.exit(1)

KANBAN = PROJECT_DIR / 'kanban'
OUTBOX = KANBAN / 'notify_outbox.jsonl'
STATE = KANBAN / '.notify_sender_state.json'
RETRY = KANBAN / 'notify_sender_retry.jsonl'
DEAD = KANBAN / 'notify_sender_deadletter.jsonl'
LOG = KANBAN / 'notify_sender.log'
LOCK = KANBAN / '.notify_sender.lock'
CONF = KANBAN / 'notify_sender.json'
MAX_RETRY = 5

for p in [KANBAN, OUTBOX, RETRY, DEAD, LOG]:
    p.mkdir(parents=True, exist_ok=True) if p == KANBAN else p.touch(exist_ok=True)


def log(msg):
    ts = time.strftime('%Y-%m-%dT%H:%M:%S%z')
    with LOG.open('a', encoding='utf-8') as f:
        f.write(f'[{ts}] {msg}\n')


def load_state():
    if not STATE.exists():
        return {'cursor': 0}
    try:
        return json.loads(STATE.read_text(encoding='utf-8'))
    except Exception:
        return {'cursor': 0}


def save_state(s):
    STATE.write_text(json.dumps(s, ensure_ascii=False), encoding='utf-8')


def load_conf():
    if not CONF.exists():
        return {'enabled': False, 'channel': 'telegram', 'target': ''}
    try:
        return json.loads(CONF.read_text(encoding='utf-8'))
    except Exception:
        return {'enabled': False, 'channel': 'telegram', 'target': ''}


def fmt(evt: dict):
    return (
        f"[敏捷兵工厂·全量推送]\n"
        f"时间: {evt.get('ts','')}\n"
        f"阶段: {evt.get('stage','')}\n"
        f"级别: {evt.get('level','')}\n"
        f"进度: {evt.get('progress','')}\n"
        f"详情: {evt.get('detail','')}\n"
        f"凭证: {evt.get('credential','')}"
    )


def send_evt(evt, conf):
    msg = fmt(evt)
    cmd = [
        'openclaw', 'message', 'send',
        '--channel', conf.get('channel', 'telegram'),
        '--target', conf.get('target', ''),
        '--message', msg,
        '--json'
    ]
    r = subprocess.run(cmd, capture_output=True, text=True, timeout=25)
    ok = r.returncode == 0
    detail = (r.stdout + r.stderr).strip()[:500]
    return ok, detail


def append(path: Path, obj: dict):
    with path.open('a', encoding='utf-8') as f:
        f.write(json.dumps(obj, ensure_ascii=False) + '\n')


with LOCK.open('w') as lf:
    try:
        fcntl.flock(lf, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        print('notify sender already running')
        sys.exit(0)

    log('sender started')
    warned_disabled = False
    while True:
        conf = load_conf()
        if not conf.get('enabled') or not conf.get('target'):
            if not warned_disabled:
                log('sender disabled or target missing')
                warned_disabled = True
            time.sleep(LOOP_SEC)
            continue
        warned_disabled = False

        # ingest new outbox events into retry queue
        st = load_state()
        with OUTBOX.open('r', encoding='utf-8') as f:
            f.seek(st.get('cursor', 0))
            lines = f.readlines()
            st['cursor'] = f.tell()
        if lines:
            now = int(time.time())
            for ln in lines:
                if not ln.strip():
                    continue
                evt = json.loads(ln)
                append(RETRY, {
                    'status': 'pending', 'attempt': 0, 'next_retry_at': now,
                    'event': evt, 'created_at': now, 'updated_at': now
                })
            save_state(st)
            log(f'ingested_outbox={len(lines)}')

        # process retry queue
        now = int(time.time())
        rows = [json.loads(x) for x in RETRY.read_text(encoding='utf-8').splitlines() if x.strip()]
        new_rows = []
        for rec in rows:
            if rec.get('status') in ('sent', 'dead'):
                new_rows.append(rec); continue
            if rec.get('next_retry_at', 0) > now:
                new_rows.append(rec); continue
            ok, detail = send_evt(rec.get('event', {}), conf)
            rec['attempt'] = int(rec.get('attempt', 0)) + 1
            rec['updated_at'] = now
            rec['last_detail'] = detail
            if ok:
                rec['status'] = 'sent'
            else:
                if rec['attempt'] >= MAX_RETRY:
                    rec['status'] = 'dead'
                    append(DEAD, rec)
                else:
                    rec['status'] = 'pending'
                    rec['next_retry_at'] = now + min(120, 2 ** rec['attempt'])
            new_rows.append(rec)

        with RETRY.open('w', encoding='utf-8') as f:
            for r in new_rows:
                f.write(json.dumps(r, ensure_ascii=False) + '\n')

        time.sleep(LOOP_SEC)
