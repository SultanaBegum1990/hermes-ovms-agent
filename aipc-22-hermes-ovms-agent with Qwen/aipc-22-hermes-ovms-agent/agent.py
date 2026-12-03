#!/usr/bin/env python3
"""A small local agent loop driven by OVMS tool calls (stdlib only).

The model may only touch files inside agent_files/ in this repo folder.
Every tool call is printed as a TOOL CALL: line — that line, plus the changed
file on disk, is the only trustworthy success signal. If the model answers in
prose instead of calling a tool, the parser or template is wrong; see
check_ovms.py and the README Troubleshooting section.
"""
import argparse, json, os, sys
from ovms_client import chat, first_message

BASE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "agent_files")
os.makedirs(BASE, exist_ok=True)

def _safe(name):
    path = os.path.abspath(os.path.join(BASE, name))
    if not path.startswith(BASE + os.sep) and path != BASE:
        raise ValueError(f"refusing path outside the workspace: {name}")
    return path

TOOLS = [
    {"type": "function", "function": {
        "name": "list_files",
        "description": "List the files in the agent workspace folder.",
        "parameters": {"type": "object", "properties": {}}}},
    {"type": "function", "function": {
        "name": "read_file",
        "description": "Read a file from the agent workspace folder.",
        "parameters": {"type": "object", "properties": {
            "name": {"type": "string", "description": "File name, e.g. notes.txt"}},
            "required": ["name"]}}},
    {"type": "function", "function": {
        "name": "write_file",
        "description": "Write text to a file in the agent workspace folder.",
        "parameters": {"type": "object", "properties": {
            "name": {"type": "string", "description": "File name, e.g. notes.txt"},
            "content": {"type": "string", "description": "Full text to write"}},
            "required": ["name", "content"]}}},
]

SYSTEM = (
    "You are a local file agent. You have three tools: list_files, read_file, "
    "write_file. They only work inside one workspace folder. Use the tools to "
    "complete the user's task; do not describe what you would do, do it. "
    "When the task is done, give a short summary of what changed."
)

def run_tool(name, args):
    if name == "list_files":
        return "\n".join(sorted(os.listdir(BASE))) or "(empty)"
    if name == "read_file":
        with open(_safe(args["name"]), encoding="utf-8") as f:
            return f.read()
    if name == "write_file":
        with open(_safe(args["name"]), "w", encoding="utf-8") as f:
            f.write(args["content"])
        return f"Wrote {args['name']}."
    return f"Unknown tool: {name}"

def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("task", nargs="?", default="List the files in the workspace folder and tell me how many there are.")
    ap.add_argument("--base-url", default="http://localhost:8001/v3")
    ap.add_argument("--model", default="Qwen3-8B-int4-ov")
    ap.add_argument("--rounds", type=int, default=8)
    args = ap.parse_args()

    messages = [{"role": "system", "content": SYSTEM},
                {"role": "user", "content": args.task}]
    for round_no in range(1, args.rounds + 1):
        try:
            resp = chat(args.base_url, args.model, messages, tools=TOOLS, max_tokens=1024)
        except Exception as e:
            print(f"OVMS request failed: {e}", file=sys.stderr)
            print("Is the container running? Run: python check_ovms.py", file=sys.stderr)
            sys.exit(1)
        msg = first_message(resp)
        if msg is None:
            print("No choices in the response:", resp, file=sys.stderr)
            sys.exit(1)
        calls = msg.get("tool_calls") or []
        if not calls:
            print(f"\nFINAL (round {round_no}): {msg.get('content') or ''}")
            print("\nVerify on disk: the files in agent_files/ should match what the agent said it did.")
            return
        messages.append({"role": "assistant", "content": msg.get("content") or "", "tool_calls": calls})
        for call in calls:
            fn = call.get("function", {})
            name = fn.get("name", "")
            try:
                fn_args = json.loads(fn.get("arguments") or "{}")
            except json.JSONDecodeError:
                fn_args = {}
            print(f"TOOL CALL: {name}({json.dumps(fn_args)})")
            try:
                result = run_tool(name, fn_args)
            except Exception as e:
                result = f"ERROR: {e}"
            messages.append({"role": "tool", "tool_call_id": call.get("id", ""),
                             "name": name, "content": str(result)})
    print("Stopped after the round limit without a final answer.", file=sys.stderr)
    sys.exit(1)

if __name__ == "__main__":
    main()
