#!/usr/bin/env bash
set -u
# Creates a local-only branch setting ARG APP_MODE=broken in Dockerfile to test automatic rollback.
git switch -c lab22-broken-release-demo || exit 1
sed -i 's/ARG APP_MODE=ok/ARG APP_MODE=broken/' day-22-cicd-ec2-pipeline/Dockerfile
echo "Created local branch lab22-broken-release-demo. Never merge; delete after testing."
