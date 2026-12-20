"""Harbourline notes: a tiny JSON API used as the workload for this lab.

Standard library only, so every finding in the image scans comes from the base image,
not from app dependencies. Notes are kept in memory: the container's root filesystem is
read-only.
"""

import json
import os
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

MAX_BODY = 4096
MAX_NOTES = 100

_notes: list[dict] = []
_lock = threading.Lock()


class Handler(BaseHTTPRequestHandler):
    server_version = "notes"
    sys_version = ""  # don't advertise the Python version

    def _send(self, status: int, payload: dict | list) -> None:
        body = json.dumps(payload).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("X-Content-Type-Options", "nosniff")
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self) -> None:
        if self.path == "/healthz":
            self._send(200, {"status": "ok"})
        elif self.path == "/api/notes":
            with _lock:
                self._send(200, list(_notes))
        else:
            self._send(404, {"error": "not found"})

    def do_POST(self) -> None:
        if self.path != "/api/notes":
            self._send(404, {"error": "not found"})
            return
        try:
            length = int(self.headers.get("Content-Length", "0"))
        except ValueError:
            length = -1
        if length <= 0 or length > MAX_BODY:
            self._send(400, {"error": f"body must be 1-{MAX_BODY} bytes"})
            return
        try:
            data = json.loads(self.rfile.read(length))
            text = data["text"]
            if not isinstance(text, str) or not text.strip():
                raise ValueError
        except (ValueError, KeyError, TypeError):
            self._send(400, {"error": 'expected {"text": "..."}'})
            return
        with _lock:
            if len(_notes) >= MAX_NOTES:
                self._send(507, {"error": "note limit reached"})
                return
            note = {"id": len(_notes) + 1, "text": text.strip()[:500]}
            _notes.append(note)
        self._send(201, note)

    def log_message(self, fmt: str, *args) -> None:  # one line per request on stdout
        print(f"{self.address_string()} {fmt % args}", flush=True)


def main() -> None:
    port = int(os.environ.get("PORT", "8080"))
    ThreadingHTTPServer(("0.0.0.0", port), Handler).serve_forever()


if __name__ == "__main__":
    main()
