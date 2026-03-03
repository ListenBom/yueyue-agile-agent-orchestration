#!/usr/bin/env python3
import json, sys, fcntl
from pathlib import Path

if len(sys.argv) < 2:
    print("usage: pop_dispatch.py <project_dir>", file=sys.stderr)
    sys.exit(2)

project_dir = Path(sys.argv[1])
queue = project_dir / "kanban" / "dispatch_queue.jsonl"
lock = project_dir / "kanban" / ".dispatch_pop.lock"
queue.parent.mkdir(parents=True, exist_ok=True)
queue.touch(exist_ok=True)

with lock.open("w") as lf:
    fcntl.flock(lf, fcntl.LOCK_EX)
    lines = queue.read_text(encoding="utf-8").splitlines()
    if not lines:
        print("{}")
        sys.exit(0)
    first = lines[0]
    rest = lines[1:]
    queue.write_text(("\n".join(rest) + ("\n" if rest else "")), encoding="utf-8")

try:
    obj = json.loads(first)
except Exception:
    obj = {"raw": first}
print(json.dumps(obj, ensure_ascii=False))
