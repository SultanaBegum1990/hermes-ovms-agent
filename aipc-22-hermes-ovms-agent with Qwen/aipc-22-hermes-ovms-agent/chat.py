#!/usr/bin/env python3
"""Plain chat with Qwen served by OVMS (stdlib only, no tools, no file changes).

Just a conversation: you type, Qwen answers. The model runs locally on your
Intel PC through OVMS — nothing leaves the machine.
Type /quit or /exit to stop, /clear to start a fresh conversation.
"""
import argparse, sys
from ovms_client import chat, first_message

SYSTEM = "You are Qwen, a helpful assistant running locally on the user's Intel AI PC."

def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--base-url", default="http://localhost:8001/v3")
    ap.add_argument("--model", default="Qwen3-8B-int4-ov")
    ap.add_argument("--max-tokens", type=int, default=1024)
    args = ap.parse_args()

    messages = [{"role": "system", "content": SYSTEM}]
    print(f"Chatting with {args.model} on {args.base_url}  (type /quit to stop, /clear for a fresh chat)")
    while True:
        try:
            text = input("\nYou: ").strip()
        except (EOFError, KeyboardInterrupt):
            print("\nBye.")
            return
        if not text:
            continue
        if text in ("/quit", "/exit"):
            print("Bye.")
            return
        if text == "/clear":
            messages = [{"role": "system", "content": SYSTEM}]
            print("Fresh conversation started.")
            continue
        messages.append({"role": "user", "content": text})
        try:
            resp = chat(args.base_url, args.model, messages,
                        max_tokens=args.max_tokens, temperature=0.7)
        except Exception as e:
            print(f"\nQwen: (request failed: {e})")
            print("Is the server running? Run: python check_ovms.py")
            messages.pop()
            continue
        msg = first_message(resp)
        reply = (msg or {}).get("content") or ""
        print(f"\nQwen: {reply}")
        messages.append({"role": "assistant", "content": reply})

if __name__ == "__main__":
    main()
