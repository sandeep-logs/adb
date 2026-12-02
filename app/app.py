"""Minimal HTTP service which Uses Python's standard library so the runtime container needs zero third-party
packages, keeping the attack surface and CVE footprint minimal.
"""

from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
import signal
import sys
import threading


PORT = int(os.environ.get("PORT", "8080"))
HOST = os.environ.get("HOST", "0.0.0.0")


class HelloHandler(BaseHTTPRequestHandler):
    """Handles application and health-check routes."""

    def do_GET(self) -> None:  # noqa: N802 (BaseHTTPRequestHandler naming)
        if self.path == "/healthz":
            self._send_json(200, {"status": "ok"})
            return

        if self.path == "/":
            self._send_json(
                200,
                {
                    "message": "Hello, World!",
                    "service": "adb-hello",
                    "uid": os.getuid() if hasattr(os, "getuid") else None,
                },
            )
            return

        self._send_json(404, {"error": "not found"})

    def _send_json(self, status_code: int, payload: dict) -> None:
        body = json.dumps(payload).encode("utf-8")
        self.send_response(status_code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, format: str, *args: object) -> None:
        """Emit structured single-line JSON logs to stdout for container log collectors."""
        entry = {
            "client": self.client_address[0],
            "method": self.command,
            "path": self.path,
            "message": format % args,
        }
        sys.stdout.write(json.dumps(entry) + "\n")
        sys.stdout.flush()


def run_server() -> None:
    """Start the HTTP server and shut down cleanly on SIGTERM/SIGINT."""
    server = ThreadingHTTPServer((HOST, PORT), HelloHandler)

    def _shutdown(signum: int, _frame: object) -> None:
        sys.stdout.write(json.dumps({"event": "shutdown", "signal": signum}) + "\n")
        sys.stdout.flush()
        # shutdown() must run in a separate thread to avoid deadlocking serve_forever().
        threading.Thread(target=server.shutdown, daemon=True).start()

    signal.signal(signal.SIGTERM, _shutdown)
    signal.signal(signal.SIGINT, _shutdown)

    sys.stdout.write(
        json.dumps({"event": "startup", "host": HOST, "port": PORT}) + "\n"
    )
    sys.stdout.flush()

    try:
        server.serve_forever()
    finally:
        server.server_close()


if __name__ == "__main__":
    run_server()
