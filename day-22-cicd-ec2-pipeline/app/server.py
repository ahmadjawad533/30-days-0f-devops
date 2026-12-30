#!/usr/bin/env python3
"""Day 22 HTTP app with APP_MODE=broken switch for rollback testing."""

import http.server
import os
import sys


class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/health":
            if os.environ.get("APP_MODE", "ok") == "broken":
                self.send_response(500)
                self.end_headers()
                self.wfile.write(b"broken\n")
                return
            self.send_response(200)
            self.end_headers()
            self.wfile.write(b"ok\n")
            return
        rev = os.environ.get("APP_REVISION", "dev")
        self.send_response(200)
        self.end_headers()
        self.wfile.write(f"lab22-app revision={rev}\n".encode())

    def log_message(self, fmt, *args):
        pass


if __name__ == "__main__":
    port = int(os.environ.get("APP_PORT", "8080"))
    http.server.HTTPServer(("0.0.0.0", port), Handler).serve_forever()
    sys.exit(0)
