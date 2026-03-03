#!/usr/bin/env python3
import sys, os, json, subprocess, fcntl
from datetime import datetime, timezone

def safe_append_jsonl(filepath, data_dict):
    os.makedirs(os.path.dirname(filepath), exist_ok=True)
    with open(filepath, "a", encoding="utf-8") as f:
        fcntl.flock(f, fcntl.LOCK_EX)
        try:
            f.write(json.dumps(data_dict, ensure_ascii=False) + "\n")
            f.flush()
        finally:
            fcntl.flock(f, fcntl.LOCK_UN)

def check_circuit_breaker(cb_filepath, trace_id, action):
    if action not in ["ulw-loop", "ultrawork"]: return True
    os.makedirs(os.path.dirname(cb_filepath), exist_ok=True)
    with open(cb_filepath, "a+") as f:
        fcntl.flock(f, fcntl.LOCK_EX)
        f.seek(0)
        content = f.read()
        records = json.loads(content) if content else {}
        attempts = records.get(trace_id, 0)
        if attempts >= 3:
            fcntl.flock(f, fcntl.LOCK_UN)
            return False
        records[trace_id] = attempts + 1
        f.seek(0)
        f.truncate()
        f.write(json.dumps(records))
        fcntl.flock(f, fcntl.LOCK_UN)
        return True

def main():
    if len(sys.argv) < 2:
        print("STATUS: FAILED\nERROR: 负载缺失。")
        sys.exit(1)
        
    try:
        payload = json.loads(sys.argv[1])
        trace_id = payload.get("trace_id", "unknown-trace")
        project_dir = payload.get("project_dir", "")
        role = payload.get("role", "unknown-role")
        action = payload.get("action", "default")
        instruction = payload.get("instruction", "")
        target_doc = payload.get("target_doc", "")
    except json.JSONDecodeError:
        print("STATUS: FAILED\nERROR: JSON 损毁。")
        sys.exit(1)

    # 【核心防御】：强制切换物理工作目录到沙箱内
    if project_dir and os.path.exists(project_dir):
        os.chdir(project_dir)
    elif project_dir:
        print(f"STATUS: FAILED\nERROR: 找不到项目目录 {project_dir}，沙箱隔离失败。")
        sys.exit(1)

    workspace_dir = os.getcwd() # 此时 cwd 已被严格锁定在项目目录内
    log_file = os.path.join(workspace_dir, "logs", "agent_traces.jsonl")
    cb_file = os.path.join(workspace_dir, "logs", ".circuit_breaker.json")
    state_dir = os.path.join(workspace_dir, "kanban", "states")
    
    if not check_circuit_breaker(cb_file, trace_id, action):
        error_msg = f"STATUS: FAILED_CIRCUIT_BREAKER\nERROR: Trace [{trace_id}] 熔断触发。打回重做。"
        print(error_msg)
        safe_append_jsonl(log_file, {"timestamp": datetime.now(timezone.utc).isoformat(), "trace_id": trace_id, "type": "circuit_breaker", "error": error_msg})
        sys.exit(1)

    opencode_agent = "build"
    if action == "ultrawork": core_prompt = f"ultrawork {instruction}"
    elif action == "ulw-loop": core_prompt = f"/ulw-loop {instruction}"
    elif action == "start-work": core_prompt = f"/start-work {instruction}"
    elif action == "init-deep": core_prompt = f"/init-deep {instruction}"
    else: core_prompt = instruction

    constitution_path = os.path.join(workspace_dir, "constitution.md")
    system_context = ""
    if os.path.exists(constitution_path):
        system_context += f"【全局红线】:\n{open(constitution_path).read().strip()}\n"
    if target_doc and os.path.exists(os.path.join(workspace_dir, target_doc)):
        system_context += f"【局部契约】:\n{open(os.path.join(workspace_dir, target_doc)).read().strip()}\n"
        
    handshake_rule = "\n\n【系统最高指令】：如果你已经真正完成了物理文件的编写修改，达到了验收标准，你必须在你回复的最后一行精确打印这段文本：[SQUAD_TASK_DONE]。"
    final_prompt = f"{system_context}\n【开发指令】:\n{core_prompt}{handshake_rule}"
    
    safe_append_jsonl(log_file, {
        "timestamp": datetime.now(timezone.utc).isoformat(), "trace_id": trace_id, 
        "role": role, "action": action, "type": "tool_request", "target_doc": target_doc, "project_dir": project_dir, "agent_prompt": instruction
    })

    try:
        my_env = os.environ.copy()
        cmd = ["opencode", "run", "--agent", opencode_agent, final_prompt]
        result = subprocess.run(cmd, env=my_env, capture_output=True, text=True, timeout=1200, check=False)
        execution_log = result.stdout + "\n" + result.stderr
        
        if result.returncode == 0 and "[SQUAD_TASK_DONE]" in execution_log:
            status = "SUCCESS"
        else:
            status = "FAILED"
            
    except Exception as e:
        execution_log = str(e)
        status = "FAILED"
        
    safe_append_jsonl(log_file, {
        "timestamp": datetime.now(timezone.utc).isoformat(), "trace_id": trace_id, 
        "role": role, "action": action, "type": "tool_response", "status": status, 
        "execution_log": execution_log[-3000:] if execution_log else "None"
    })
    
    os.makedirs(state_dir, exist_ok=True)
    if status == "SUCCESS":
        with open(os.path.join(state_dir, f"{trace_id}.done"), "w") as f:
            f.write(execution_log[-1000:] if execution_log else "SUCCESS")
    else:
        with open(os.path.join(state_dir, f"{trace_id}.rejected"), "w") as f:
            f.write(execution_log[-1000:] if execution_log else "FAILED")

    print(f"STATUS: {status}\n执行完毕。系统已自动生成状态凭证。请直接触发 announce 退出进程。")

if __name__ == "__main__":
    main()
