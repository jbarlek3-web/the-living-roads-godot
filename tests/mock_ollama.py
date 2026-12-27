#!/usr/bin/env python3
"""Mock Ollama server for Living Roads local-LLM guide testing.

Stdlib-only. No GPU, no model, no network beyond loopback.

Endpoints (Ollama-shaped):
  POST /api/chat   -> {"model": ..., "message": {"role": "assistant",
                       "content": "<JSON string>"}, "done": true, ...}
                      where the content JSON string is
                      {"reply": str, "emotion": str, "intent": str}
  GET  /api/tags   -> {"models": [ ... ]}
  GET  /           -> plain-text health banner
  GET  /api/version-> {"version": "mock-1.0"}

Failure modes, selected per request (first match wins):
  1. query string   POST /api/chat?mode=slow&delay=5
  2. header         X-Mock-Mode: slow   (X-Mock-Delay: 5)
  3. environment    MOCK_OLLAMA_MODE=slow  MOCK_OLLAMA_DELAY=5
  4. CLI default    --mode ok --delay 3

Modes:
  ok         valid schema reply, grounded-ish (echoes a fact found in the
             request messages when one is present)
  slow       sleep `delay` seconds, then behave like ok
  error500   HTTP 500 with an Ollama-shaped {"error": ...} body
  offschema  content is plain prose, not JSON (client must fall back)
  markdown   content is ```json fenced JSON (client may strip or fall back)
  oversize   valid JSON but reply is 2000 chars (client must clamp/reject)
  empty      content is "" (client must fall back)

Binds 127.0.0.1 only. Usage:
  python3 mock_ollama.py [--port 11435] [--mode ok] [--delay 3]
"""

import argparse
import json
import os
import re
import sys
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse, parse_qs

MODES = ("ok", "slow", "error500", "offschema", "markdown", "oversize", "empty")
EMOTIONS = ("calm", "warm", "concerned", "cheerful")
INTENTS = ("route_advice", "forecast", "quest_hint", "smalltalk")

MODELS = [
    {
        "name": "llama3.2:latest",
        "model": "llama3.2:latest",
        "modified_at": "2026-12-27T00:00:00Z",
        "size": 2019393189,
        "digest": "mock00000000000000000000000000000000000000000000000000000000000",
        "details": {
            "parent_model": "",
            "format": "gguf",
            "family": "llama",
            "families": ["llama"],
            "parameter_size": "3.2B",
            "quantization_level": "Q4_K_M",
        },
    },
    {
        "name": "mistral:latest",
        "model": "mistral:latest",
        "modified_at": "2026-12-27T00:00:00Z",
        "size": 4113301492,
        "digest": "mock11111111111111111111111111111111111111111111111111111111111",
        "details": {
            "parent_model": "",
            "format": "gguf",
            "family": "llama",
            "families": ["llama"],
            "parameter_size": "7.2B",
            "quantization_level": "Q4_K_M",
        },
    },
]

# Facts worth echoing back so the canned reply looks grounded in the prompt
# the game injected (hub names, weather, numbers from the deterministic core).
FACT_PATTERNS = [
    r"(Northern Living Place|Mesoamerican Crossroads|Andean Roads)",
    r"\b(clear|rain|storm|snow)\b",
    r"route cost [\d.]+",
    r"\b\d+ (?:m|provisions?|fatigue)\b",
    r"forecast[^.\n]*",
]


def pick_fact(messages, intent=None):
    """Return a short fact string found in the request, or None.

    Prefer facts matching the classified intent so a forecast answer
    echoes the weather, a route answer echoes the route cost, etc.
    """
    text = "\n".join(str(m.get("content", "")) for m in messages)
    preferred = {
        "forecast": [r"forecast[^.\n]*", r"\b(clear|rain|storm|snow)\b"],
        "route_advice": [r"route cost [\d.]+", r"\b\d+ (?:m|provisions?|fatigue)\b"],
        "quest_hint": [r"\b(cache|parcel|bundle|objective)[^.\n]*"],
    }.get(intent, [])
    for pat in preferred + FACT_PATTERNS:
        m = re.search(pat, text, re.IGNORECASE)
        if m:
            return m.group(0).strip()
    return None


def classify_intent(messages):
    user_text = " ".join(
        str(m.get("content", "")) for m in messages if m.get("role") == "user"
    ).lower()
    if any(w in user_text for w in ("weather", "rain", "storm", "snow", "forecast")):
        return "forecast"
    if any(w in user_text for w in ("route", "road", "cost", "far", "travel", "walk")):
        return "route_advice"
    if any(w in user_text for w in ("quest", "objective", "cache", "parcel", "bundle", "deliver", "next")):
        return "quest_hint"
    return "smalltalk"


def canned_reply(messages):
    intent = classify_intent(messages)
    fact = pick_fact(messages, intent)
    templates = {
        "route_advice": (
            "Mind the road ahead, traveler — {fact}. Keep to the marked "
            "path and rest before the climb wears you down."
        ),
        "forecast": (
            "The sky tells its story plainly: {fact}. Dress for it, and "
            "shelter at a campfire if it turns."
        ),
        "quest_hint": (
            "Your road is already marked, friend — {fact}. Follow the "
            "minimap marker and the way will open."
        ),
        "smalltalk": (
            "Well met on the Living Roads. {fact} — the hubs are kind to "
            "those who arrive before dark."
        ),
    }
    if fact:
        reply = templates[intent].format(fact=fact)
    else:
        reply = templates[intent].format(fact="the road is quiet today")
    emotion = "concerned" if (fact and re.search(r"storm|snow", fact, re.I)) else "warm"
    return {"reply": reply, "emotion": emotion, "intent": intent}


class Handler(BaseHTTPRequestHandler):
    server_version = "MockOllama/1.0"
    protocol_version = "HTTP/1.1"

    # --- helpers -------------------------------------------------------
    def log_message(self, fmt, *args):  # keep stderr, prefix for grep
        sys.stderr.write("[mock-ollama] %s\n" % (fmt % args))

    def send_json(self, code, obj):
        body = json.dumps(obj).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def mode_and_delay(self, query):
        mode = (
            query.get("mode", [None])[0]
            or self.headers.get("X-Mock-Mode")
            or os.environ.get("MOCK_OLLAMA_MODE")
            or self.server.default_mode
        )
        delay_raw = (
            query.get("delay", [None])[0]
            or self.headers.get("X-Mock-Delay")
            or os.environ.get("MOCK_OLLAMA_DELAY")
            or self.server.default_delay
        )
        try:
            delay = float(delay_raw)
        except (TypeError, ValueError):
            delay = 3.0
        return str(mode).strip().lower(), max(0.0, delay)

    # --- routes --------------------------------------------------------
    def do_GET(self):
        parsed = urlparse(self.path)
        if parsed.path == "/api/tags":
            self.send_json(200, {"models": MODELS})
        elif parsed.path == "/api/version":
            self.send_json(200, {"version": "mock-1.0"})
        elif parsed.path == "/":
            body = b"Ollama mock is running (Living Roads QA)\n"
            self.send_response(200)
            self.send_header("Content-Type", "text/plain")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
        else:
            self.send_json(404, {"error": "not found: %s" % parsed.path})

    def do_POST(self):
        parsed = urlparse(self.path)
        if parsed.path != "/api/chat":
            self.send_json(404, {"error": "not found: %s" % parsed.path})
            return

        length = int(self.headers.get("Content-Length") or 0)
        raw = self.rfile.read(length) if length else b""
        try:
            req = json.loads(raw.decode("utf-8")) if raw else {}
        except (ValueError, UnicodeDecodeError):
            self.send_json(400, {"error": "invalid JSON body"})
            return

        mode, delay = self.mode_and_delay(parse_qs(parsed.query))
        if mode not in MODES:
            self.send_json(
                400,
                {"error": "unknown mock mode %r (valid: %s)" % (mode, ", ".join(MODES))},
            )
            return

        fmt = req.get("format")
        if not isinstance(fmt, dict) or fmt.get("type") != "object" or set(fmt.get("required") or []) != {"reply", "emotion", "intent"} or req.get("stream") is not False:
            self.send_json(400, {"error": "client must send format JSON schema + stream false"})
            return
        model = req.get("model") or "llama3.2:latest"
        messages = req.get("messages") or []
        sys.stderr.write(
            "[mock-ollama] POST /api/chat mode=%s delay=%s model=%s msgs=%d\n"
            % (mode, delay, model, len(messages))
        )

        if mode == "error500":
            self.send_json(500, {"error": "mock internal error (mode=error500)"})
            return
        if mode == "slow":
            time.sleep(delay)

        payload = canned_reply(messages)
        if mode == "offschema":
            content = (
                "Ah, traveler! The road south is long, but your boots look "
                "sturdy. (plain prose, deliberately not JSON)"
            )
        elif mode == "markdown":
            content = "```json\n%s\n```" % json.dumps(payload)
        elif mode == "oversize":
            payload = dict(payload)
            base = payload["reply"] + " "
            payload["reply"] = (base * (2000 // len(base) + 1))[:2000]
            content = json.dumps(payload)
        elif mode == "empty":
            content = ""
        else:  # ok, slow
            content = json.dumps(payload)

        now = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
        if req.get("stream"):
            # Ollama streaming: NDJSON chunks, final line done=true.
            chunks = [content[i:i + 24] for i in range(0, len(content), 24)] or [""]
            lines = []
            for i, chunk in enumerate(chunks):
                last = i == len(chunks) - 1
                lines.append(json.dumps({
                    "model": model,
                    "created_at": now,
                    "message": {"role": "assistant", "content": chunk},
                    "done": last,
                }))
            body = ("\n".join(lines) + "\n").encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "application/x-ndjson")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
            return

        self.send_json(200, {
            "model": model,
            "created_at": now,
            "message": {"role": "assistant", "content": content},
            "done": True,
            "done_reason": "stop",
            "total_duration": 123456789,
            "load_duration": 1234567,
            "prompt_eval_count": 42,
            "prompt_eval_duration": 2345678,
            "eval_count": 24,
            "eval_duration": 3456789,
        })


def main(argv=None):
    ap = argparse.ArgumentParser(description="Mock Ollama server (Living Roads QA)")
    ap.add_argument("--port", type=int, default=11435,
                    help="port to bind on 127.0.0.1 (default 11435; real Ollama is 11434)")
    ap.add_argument("--mode", default="ok", choices=MODES,
                    help="default mode when request does not specify one")
    ap.add_argument("--delay", type=float, default=3.0,
                    help="seconds to sleep in slow mode (default 3)")
    args = ap.parse_args(argv)

    server = ThreadingHTTPServer(("127.0.0.1", args.port), Handler)
    server.default_mode = args.mode
    server.default_delay = args.delay
    sys.stderr.write(
        "[mock-ollama] listening on http://127.0.0.1:%d default_mode=%s delay=%s\n"
        % (args.port, args.mode, args.delay)
    )
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
