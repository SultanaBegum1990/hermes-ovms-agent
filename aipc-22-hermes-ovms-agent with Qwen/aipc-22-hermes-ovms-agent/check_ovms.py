#!/usr/bin/env python3
"""Verify an OVMS server is serving Hermes 3 AND that tool calling works.

This is the check that separates "the server answers" from "the agent can act":
it asks a question that must be answered with a tool call, then reports whether
a structured tool_calls object came back. If the model answers in prose
instead, the hermes3 parser or the Hermes chat template is not loaded.
"""
import argparse, sys
from ovms_client import list_models, chat, first_message

TOOLS = [{
    "type": "function",
    "function": {
        "name": "get_time",
        "description": "Return the current time as text.",
        "parameters": {"type": "object", "properties": {}},
    },
}]

def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--base-url", default="http://localhost:8001/v3")
    ap.add_argument("--model", default="Qwen3-8B-int4-ov")
    args = ap.parse_args()

    try:
        models = list_models(args.base_url)
    except Exception as e:
        print(f"OVMS not reachable at {args.base_url}: {e}", file=sys.stderr)
        print("Is the container running?  docker ps  /  docker logs ovms-hermes", file=sys.stderr)
        sys.exit(1)
    print("Served models:", models if models else "(none — the model did not load; check docker logs ovms-hermes)")
    if args.model not in models:
        print(f"WARNING: '{args.model}' is not in the served list. Use --model <name from the list above>.", file=sys.stderr)

    resp = chat(args.base_url, args.model,
                [{"role": "user", "content": "What time is it? Use the get_time tool."}],
                tools=TOOLS, max_tokens=256)
    msg = first_message(resp)
    if msg is None:
        print("No choices in the response:", resp, file=sys.stderr)
        sys.exit(1)
    finish = (resp.get("choices") or [{}])[0].get("finish_reason")
    print("finish_reason:", finish)
    calls = msg.get("tool_calls") or []
    if calls:
        print("TOOL CALLS: OK")
        for c in calls:
            fn = c.get("function", {})
            print(f"  TOOL CALL: {fn.get('name')}({fn.get('arguments')})")
        sys.exit(0)
    print("TOOL CALLS: MISSING — the model answered in prose instead of calling the tool:")
    print(" ", (msg.get("content") or "")[:400])
    print("Likely cause: the hermes3 tool parser is not loaded.")
    print("Re-run export.ps1 / export.sh and restart the container.")
    sys.exit(2)

if __name__ == "__main__":
    main()
