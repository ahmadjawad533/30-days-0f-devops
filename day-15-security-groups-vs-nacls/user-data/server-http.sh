#!/usr/bin/env bash
set -u
# Day 15 server user-data: starts a standard-library Python HTTP listener on port 8080 via systemd-run.
mkdir -p /var/tmp/lab15-www
printf "lab15-ok\n" > /var/tmp/lab15-www/index.html
systemd-run --unit=lab15-http --property=WorkingDirectory=/var/tmp/lab15-www --property=Restart=on-failure /usr/bin/python3 -m http.server 8080
