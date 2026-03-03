#!/usr/bin/env bash
set -euo pipefail
PROJECT_DIR="${1:-}"
LEVEL="${2:-}"
CRED_FILE="${3:-}"
KANBAN_DIR="$PROJECT_DIR/kanban"
SPRINT_FILE="${SPRINT_FILE:-$(ls "$KANBAN_DIR"/sprints/*.json 2>/dev/null | head -n1 || true)}"
RULES_FILE="$KANBAN_DIR/action_rules.json"
RETRY_FILE="$KANBAN_DIR/.retry_counts.json"
QUEUE_FILE="$KANBAN_DIR/dispatch_queue.jsonl"
DECISIONS_FILE="$KANBAN_DIR/master_decisions.jsonl"
BROADCASTS_FILE="$KANBAN_DIR/broadcasts.jsonl"
NOTIFY_QUEUE_FILE="$KANBAN_DIR/notify_queue.jsonl"

if [[ -z "$PROJECT_DIR" || -z "$LEVEL" || -z "$CRED_FILE" || -z "$SPRINT_FILE" ]]; then
  exit 2
fi

mkdir -p "$KANBAN_DIR"
[[ -f "$RETRY_FILE" ]] || echo '{}' > "$RETRY_FILE"
[[ -f "$RULES_FILE" ]] || echo '{"max_retry":1}' > "$RULES_FILE"

python3 - "$LEVEL" "$CRED_FILE" "$SPRINT_FILE" "$RULES_FILE" "$RETRY_FILE" "$QUEUE_FILE" "$DECISIONS_FILE" "$KANBAN_DIR" "$BROADCASTS_FILE" "$NOTIFY_QUEUE_FILE" <<'PY'
import json,sys,datetime,os
level,cred,sprint_path,rules_path,retry_path,queue_path,decisions_path,kanban_dir,broadcasts_path,notify_queue_path = sys.argv[1:]
ts=datetime.datetime.now(datetime.timezone.utc).isoformat()
trace=cred.rsplit('.',1)[0]

with open(sprint_path,'r',encoding='utf-8') as f:
    sprint=json.load(f)
with open(rules_path,'r',encoding='utf-8') as f:
    rules=json.load(f)
with open(retry_path,'r',encoding='utf-8') as f:
    retry=json.load(f)

tasks=sprint.get('tasks',[])
by_trace={t.get('trace_id'):t for t in tasks}
cur=by_trace.get(trace)

def append_jsonl(path,obj):
    with open(path,'a',encoding='utf-8') as f:
        f.write(json.dumps(obj,ensure_ascii=False)+"\n")

def broadcast(progress, done, next_step, risk, level='info'):
    payload = {
        'ts': ts,
        'level': level,
        'current_progress': progress,
        'completed': done,
        'next_step': next_step,
        'risk': risk,
        'credential': cred
    }
    append_jsonl(broadcasts_path, payload)
    append_jsonl(notify_queue_path, {
        'ts': ts,
        'stage': 'state_reduced',
        'level': level,
        'progress': progress,
        'detail': f"completed={done}; next={next_step}; risk={risk}",
        'credential': cred
    })

if not cur:
    append_jsonl(decisions_path,{"ts":ts,"decision":"ignore_unknown_credential","credential":cred})
    broadcast("凭证未匹配任务，忽略该事件", "无", "等待下一条有效凭证", "可能是脏文件或命名不一致", level='warn')
    with open(sprint_path,'w',encoding='utf-8') as f: json.dump(sprint,f,ensure_ascii=False,indent=2)
    with open(retry_path,'w',encoding='utf-8') as f: json.dump(retry,f,ensure_ascii=False,indent=2)
    raise SystemExit(0)

if level == 'done':
    cur['status'] = 'DONE'
    ready=[]
    for t in tasks:
        deps=t.get('dependencies',[])
        if t.get('status') in ('BLOCKED','TODO') and deps:
            if all(by_trace.get(d,{}).get('status')=='DONE' for d in deps):
                t['status']='TODO'
                ready.append(t)
    for t in ready:
        append_jsonl(queue_path,{"ts":ts,"type":"dispatch","trace_id":t.get('trace_id'),"role":t.get('role'),"target_doc":t.get('target_doc',''),"instruction":t.get('instruction','')})
    append_jsonl(decisions_path,{"ts":ts,"decision":"done_processed","credential":cred,"enqueued":[t.get('trace_id') for t in ready]})
    broadcast(
        "状态机已消费 done 凭证",
        f"{trace} -> DONE",
        f"入队: {[t.get('trace_id') for t in ready] or '无'}",
        "无"
    )

elif level == 'rejected':
    max_retry=int(rules.get('max_retry',1))
    c=int(retry.get(trace,0))+1
    retry[trace]=c
    on_escalate = rules.get('on_escalate', 'notify_and_wait')
    if c <= max_retry:
        append_jsonl(queue_path,{"ts":ts,"type":"retry","trace_id":cur.get('trace_id'),"role":cur.get('role'),"target_doc":cur.get('target_doc',''),"instruction":cur.get('retry_instruction',cur.get('instruction',''))})
        append_jsonl(decisions_path,{"ts":ts,"decision":"retry_enqueued","credential":cred,"retry":c,"max_retry":max_retry})
        broadcast(
            "任务被拒绝，触发自动重试",
            f"{trace} 第{c}次 rejected",
            f"重试已入队（上限 {max_retry}）",
            "若再次失败将升级决策"
        )
    else:
        cur['status']='REJECTED_BLOCK'
        append_jsonl(decisions_path,{"ts":ts,"decision":"escalate_human","credential":cred,"retry":c,"max_retry":max_retry,"on_escalate":on_escalate})
        open(os.path.join(kanban_dir,'.needs_human_decision'),'a',encoding='utf-8').close()
        broadcast(
            "重试次数耗尽，进入升级分流",
            f"{trace} 达到 retry={c}>{max_retry}",
            f"升级策略: {on_escalate}",
            "若不处理会阻塞后续依赖任务",
            level='warn'
        )
        if on_escalate == 'auto_retry_with_patch':
            append_jsonl(queue_path,{"ts":ts,"type":"retry_escalated","trace_id":cur.get('trace_id'),"role":cur.get('role'),"target_doc":cur.get('target_doc',''),"instruction":cur.get('escalation_instruction',cur.get('retry_instruction',cur.get('instruction','')))})
            cur['status']='TODO'
            append_jsonl(decisions_path,{"ts":ts,"decision":"auto_retry_with_patch_enqueued","credential":cred})
            broadcast(
                "升级策略已自动执行",
                f"{trace} 从 REJECTED_BLOCK 回到 TODO",
                "已入队 escalation retry",
                "需关注是否重复失败",
                level='warn'
            )

# refresh global sprint status
statuses = [str(t.get('status','')).upper() for t in tasks]
if statuses and all(s == 'DONE' for s in statuses):
    sprint['global_status'] = 'DONE'
elif any(s == 'REJECTED_BLOCK' for s in statuses):
    sprint['global_status'] = 'BLOCKED'
else:
    sprint['global_status'] = 'IN_PROGRESS'

with open(sprint_path,'w',encoding='utf-8') as f: json.dump(sprint,f,ensure_ascii=False,indent=2)
with open(retry_path,'w',encoding='utf-8') as f: json.dump(retry,f,ensure_ascii=False,indent=2)
PY
