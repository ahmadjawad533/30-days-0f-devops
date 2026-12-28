#!/usr/bin/env bash
set -u
# Minimal Day 13 user-data: writes a marker file only (no secrets, no packages).
date -u +"%Y-%m-%dT%H:%M:%SZ" > /var/tmp/lab13-ready
chmod 644 /var/tmp/lab13-ready
