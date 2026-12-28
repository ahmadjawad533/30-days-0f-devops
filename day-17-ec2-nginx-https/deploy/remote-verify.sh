#!/usr/bin/env bash
set -u
systemctl is-active lab17-app.service
systemctl is-active nginx
nginx -t
curl -sk https://127.0.0.1/health
echo
curl -sk https://127.0.0.1/version
echo
