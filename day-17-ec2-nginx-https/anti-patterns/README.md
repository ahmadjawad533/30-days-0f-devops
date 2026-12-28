# Day 17 Anti-Patterns — NEVER APPLY THESE

1. `gunicorn-bound-all-interfaces.txt` — Binding Gunicorn to `0.0.0.0:8000` exposes the app server directly instead of keeping it on `127.0.0.1:8000` behind Nginx.
2. `long-lived-hsts-in-lab.txt` — Setting `Strict-Transport-Security: max-age=63072000` on an ephemeral lab domain locks browsers into HTTPS after teardown.
3. `certbot-nginx-plugin.txt` — Using `certbot --nginx` or `--standalone` mutates managed Nginx files or conflicts with port 80; use `--webroot` instead.
4. `running-as-root.txt` — Running Gunicorn as `root` in systemd instead of a dedicated `nologin` user (`lab17app`).
5. `corrected-deploy.txt` — Gunicorn on `127.0.0.1:8000` as `lab17app`, Nginx with `http2 on;`, `--webroot` Certbot, `nginx -t` before reload, no long-lived HSTS.
