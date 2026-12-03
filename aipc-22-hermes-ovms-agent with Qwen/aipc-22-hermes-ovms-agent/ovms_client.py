"""Minimal OpenAI-compatible client for a local OVMS server (stdlib only).

OVMS speaks the OpenAI chat API at /v3, not /v1:
  GET  {base}/models
  POST {base}/chat/completions
"""
import json, urllib.request

def list_models(base_url, timeout=30):
    """Return the list of served model names from GET /v3/models."""
    with urllib.request.urlopen(base_url.rstrip("/") + "/models", timeout=timeout) as r:
        data = json.load(r)
    models = data.get("data", data if isinstance(data, list) else [])
    return [m.get("id", m) if isinstance(m, dict) else m for m in models]

def chat(base_url, model, messages, tools=None, max_tokens=512, temperature=0.2, timeout=300):
    """POST /v3/chat/completions. Returns the raw response dict."""
    body = {"model": model, "messages": messages,
            "max_tokens": max_tokens, "temperature": temperature}
    if tools:
        body["tools"] = tools
    req = urllib.request.Request(
        base_url.rstrip("/") + "/chat/completions",
        data=json.dumps(body).encode(),
        headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return json.load(r)

def first_message(response):
    """The assistant message of the first choice, or None."""
    choices = response.get("choices") or []
    if not choices:
        return None
    return choices[0].get("message")
