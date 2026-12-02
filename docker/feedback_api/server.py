"""Tiny feedback API for the Jetdelve tester survey (standard library only).

POST /api/feedback  -> saves the JSON body as one file in REVIEWS_DIR
GET  /api/health    -> {"ok": true}

Spam protection: size limit, honeypot field, per-client rate limit.
The client IP is never stored, only a salted hash (to spot duplicate submissions).
"""
import hashlib
import json
import os
import secrets
import threading
import time
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

REVIEWS_DIR = os.environ.get("REVIEWS_DIR", "/reviews")
PORT = int(os.environ.get("PORT", "8080"))
SALT = os.environ.get("IP_SALT") or secrets.token_hex(16)
MAX_BODY = 128 * 1024
MAX_STR = 4000
RATE_LIMIT = 6          # submissions...
RATE_WINDOW = 600       # ...per 10 minutes per client

_hits: dict[str, list[float]] = {}
_lock = threading.Lock()


def _clean(value, depth=0):
    """Trim strings, cap list/dict sizes and nesting so one submission can't be abused."""
    if depth > 6:
        return None
    if isinstance(value, str):
        return value[:MAX_STR]
    if isinstance(value, bool) or value is None:
        return value
    if isinstance(value, (int, float)):
        return value
    if isinstance(value, list):
        return [_clean(v, depth + 1) for v in value[:100]]
    if isinstance(value, dict):
        out = {}
        for k, v in list(value.items())[:200]:
            out[str(k)[:80]] = _clean(v, depth + 1)
        return out
    return str(value)[:MAX_STR]


def _rate_limited(client: str) -> bool:
    now = time.time()
    with _lock:
        hits = [t for t in _hits.get(client, []) if now - t < RATE_WINDOW]
        if len(hits) >= RATE_LIMIT:
            _hits[client] = hits
            return True
        hits.append(now)
        _hits[client] = hits
        return False


class Handler(BaseHTTPRequestHandler):
    server_version = "JetdelveFeedback/1.0"

    def _client(self) -> str:
        fwd = self.headers.get("X-Forwarded-For", "")
        if fwd:
            return fwd.split(",")[0].strip()
        return self.headers.get("X-Real-IP") or self.client_address[0]

    def _send(self, code: int, payload: dict) -> None:
        body = json.dumps(payload).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if self.path.rstrip("/") == "/api/health":
            self._send(200, {"ok": True})
        else:
            self._send(404, {"ok": False, "error": "not found"})

    def do_POST(self):
        if self.path.rstrip("/") != "/api/feedback":
            self._send(404, {"ok": False, "error": "not found"})
            return
        try:
            length = int(self.headers.get("Content-Length", "0"))
        except ValueError:
            length = 0
        if length <= 0 or length > MAX_BODY:
            self._send(413, {"ok": False, "error": "body too large or empty"})
            return
        try:
            data = json.loads(self.rfile.read(length).decode("utf-8"))
        except (UnicodeDecodeError, json.JSONDecodeError):
            self._send(400, {"ok": False, "error": "invalid json"})
            return
        if not isinstance(data, dict):
            self._send(400, {"ok": False, "error": "expected an object"})
            return
        # honeypot: real people never see or fill this field
        if data.get("website"):
            self._send(200, {"ok": True, "id": "thanks"})
            return
        client = self._client()
        if _rate_limited(client):
            self._send(429, {"ok": False, "error": "too many submissions, try again later"})
            return

        now = datetime.now(timezone.utc)
        review_id = secrets.token_hex(4)
        data.pop("website", None)
        record = _clean(data)
        record["_meta"] = {
            "id": review_id,
            "received_at": now.isoformat(timespec="seconds"),
            "client_hash": hashlib.sha256((SALT + client).encode()).hexdigest()[:16],
            "user_agent": (self.headers.get("User-Agent") or "")[:300],
        }
        os.makedirs(REVIEWS_DIR, exist_ok=True)
        name = f"{now.strftime('%Y-%m-%d_%H%M%S')}_{review_id}.json"
        tmp = os.path.join(REVIEWS_DIR, "." + name + ".tmp")
        with open(tmp, "w", encoding="utf-8") as fh:
            json.dump(record, fh, ensure_ascii=False, indent=2)
        os.replace(tmp, os.path.join(REVIEWS_DIR, name))
        print(f"saved review {name}", flush=True)
        self._send(200, {"ok": True, "id": review_id})

    def log_message(self, fmt, *args):  # keep container logs short
        pass


if __name__ == "__main__":
    os.makedirs(REVIEWS_DIR, exist_ok=True)
    print(f"feedback api on :{PORT}, saving to {REVIEWS_DIR}", flush=True)
    ThreadingHTTPServer(("0.0.0.0", PORT), Handler).serve_forever()
