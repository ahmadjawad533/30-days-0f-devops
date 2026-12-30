#!/usr/bin/env python3
"""Day 21 tiny HTTP server for ECR container lab."""

import http.server
import os
import sys


class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/health":
            self.send_response(200)
            self.end_headers()
            self.wfile.write(b"ok\n")
            return
        rev = os.environ.get("APP_REVISION", "dev")
        self.send_response(200)
        self.end_headers()
        self.wfile.write(f"lab21-ecr revision={rev}\n".encode())

    def log_message(self, fmt, *args):
        pass


if __name__ == "__main__":
    http.server.HTTPServer(("0.0.0.0", 8080), Handler).serve_forever()
    sys.exit(0)
