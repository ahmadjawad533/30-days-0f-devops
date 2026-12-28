#!/usr/bin/env bash
set -u
# Day 18 instance user-data: Python HTTP server on 8080 under systemd-run with IMDSv2 metadata.
cat <<'PYEOF' > /usr/local/bin/lab18_server.py
#!/usr/bin/env python3
import http.server
import urllib.request

def imds_get(path: str) -> str:
    req = urllib.request.Request(
        "http://169.254.169.254/latest/api/token",
        method="PUT",
        headers={"X-aws-ec2-metadata-token-ttl-seconds": "60"},
    )
    with urllib.request.urlopen(req, timeout=2) as r:
        token = r.read().decode()
    req2 = urllib.request.Request(
        f"http://169.254.169.254/latest/meta-data/{path}",
        headers={"X-aws-ec2-metadata-token": token},
    )
    with urllib.request.urlopen(req2, timeout=2) as r:
        return r.read().decode()

class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/health":
            self.send_response(200)
            self.end_headers()
            self.wfile.write(b"ok\n")
            return
        iid = imds_get("instance-id")
        az = imds_get("placement/availability-zone")
        self.send_response(200)
        self.end_headers()
        self.wfile.write(f"{iid} {az}\n".encode())
    def log_message(self, fmt, *args):
        pass

http.server.HTTPServer(("0.0.0.0", 8080), Handler).serve_forever()
PYEOF
chmod 755 /usr/local/bin/lab18_server.py
systemd-run --unit=lab18-http --property=Restart=on-failure /usr/bin/python3 /usr/local/bin/lab18_server.py
