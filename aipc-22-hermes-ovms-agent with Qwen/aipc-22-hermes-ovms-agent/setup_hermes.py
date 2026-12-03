#!/usr/bin/env python3
"""Check a local OVMS server and print the Hermes Desktop config to paste.
OVMS speaks the OpenAI chat API at /v3, so the base URL ends in /v3, not /v1.
"""
import argparse, sys
from ovms_client import list_models

YAML = """model:
  default: {model}
  provider: custom
  base_url: {base_url}
  context_length: 64000
"""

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
    print("Served models:", models if models else "(none)")
    if args.model not in models:
        print(f"WARNING: '{args.model}' is not in the served list. Use --model <name from the list above>.", file=sys.stderr)
    print("\nPaste into ~/.hermes/config.yaml (or use: hermes model -> Custom endpoint):\n")
    print(YAML.format(model=args.model, base_url=args.base_url))
    print("Hermes needs context >= 64000 per session; the value above is what aipc-12 uses.")
    sys.exit(0 if args.model in models else 2)

if __name__ == "__main__":
    main()
