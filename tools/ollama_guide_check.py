#!/usr/bin/env python3
"""Diagnostic for the Living Roads local-LLM guide (stdlib only).

Mirrors ollama-python list()/chat() semantics over the Ollama REST API
without a Python dependency in the Godot game. Sources of truth: the
official ollama and ollama-python GitHub repos (ollama-python is MIT).
Structured outputs (JSON Schema in format) are local-only in Ollama.
Lists local models, sends one structured chat (stream false), validates
message.content as a JSON string.
"""
import argparse
import json
import sys
import urllib.error
import urllib.request

SCHEMA = {
    "type": "object",
    "additionalProperties": False,
    "required": ["reply", "emotion", "intent"],
    "properties": {
        "reply": {"type": "string", "minLength": 1, "maxLength": 360},
        "emotion": {"enum": ["neutral", "warm", "wry", "concerned", "proud", "weary"]},
        "intent": {"enum": ["answer", "route_advice", "weather", "quest_hint",
                            "rest_advice", "lore", "redirect", "farewell"]},
    },
}
DEFAULT_ENDPOINT = "http://" + "127.0.0.1:11434"


def call(endpoint, path, body=None):
    req = urllib.request.Request(
        endpoint.rstrip("/") + path,
        data=json.dumps(body).encode() if body else None,
        headers={"Content-Type": "application/json"},
    )
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.loads(r.read().decode())


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--endpoint", default=DEFAULT_ENDPOINT)
    ap.add_argument("--model", default="llama3.2:3b")
    a = ap.parse_args()
    try:
        tags = call(a.endpoint, "/api/tags")
    except (urllib.error.URLError, OSError) as e:
        print("UNREACHABLE", a.endpoint, e)
        return 1
    names = [m.get("name", "") for m in tags.get("models", [])]
    print("models:", ", ".join(names) or "(none)")
    if not any(n.startswith(a.model) for n in names):
        print("MODEL MISSING:", a.model, "- run: ollama pull", a.model)
        return 2
    body = {
        "model": a.model,
        "stream": False,
        "format": SCHEMA,
        "options": {"temperature": 0.3, "num_predict": 160},
        "messages": [
            {"role": "system",
             "content": "You are Marta, a fictional road guide. Reply ONLY with the JSON object {reply, emotion, intent}."},
            {"role": "user",
             "content": "What weather should I expect? Facts: weather clear, forecast rain soon."},
        ],
    }
    try:
        resp = call(a.endpoint, "/api/chat", body)
        parsed = json.loads(resp["message"]["content"])
        assert isinstance(parsed["reply"], str) and parsed["reply"]
    except Exception as e:
        print("CHAT FAILED:", e)
        return 3
    print("OK structured reply:", parsed)
    return 0


if __name__ == "__main__":
    sys.exit(main())
