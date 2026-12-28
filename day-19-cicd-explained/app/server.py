#!/usr/bin/env python3
"""Day 19 local stdlib HTTP server bound to 127.0.0.1:18190."""

import http.server
import os
from pathlib import Path
import sys


def get_version(base_dir: Path) -> str:
    vfile = base_dir / "VERSION"
    return vfile.read_text(encoding="utf-8").strip() if vfile.exists() else "0.0.0"


class AppHandler(http.server.BaseHTTPRequestHandler):
    base_dir = Path(__file__).resolve().parent

    def do_GET(self):
        if self.path == "/health":
            if os.environ.get("FAIL_HEALTH", "0") == "1":
                self.send_response(500)
                self.end_headers()
                self.wfile.write(b"unhealthy\n")
                return
            self.send_response(200)
            self.end_headers()
            self.wfile.write(f"ok {get_version(self.base_dir)}\n".encode())
            return

        self.send_response(200)
        self.end_headers()
        self.wfile.write(f"lab19-app {get_version(self.base_dir)}\n".encode())

    def log_message(self, fmt, *args):
        pass


class ReusableHTTPServer(http.server.HTTPServer):
    allow_reuse_address = True


def main() -> int:
    port = int(os.environ.get("LAB19_PORT", "18190"))
    server = ReusableHTTPServer(("127.0.0.1", port), AppHandler)
    server.serve_forever()
    return 0


if __name__ == "__main__":
    sys.exit(main())
