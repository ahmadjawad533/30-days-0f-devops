# Day 22 Threats and Controls

| Threat | Control | Status |
| :--- | :--- | :--- |
| SSH key exposure or port 22 brute force | Zero SSH: no key pair, no port 22 in `lab22-app-sg`; deployment uses SSM Run Command | TO VERIFY |
| Command injection via workflow input | `deploy` validates `^sha256:[0-9a-f]{64}$` and `deploy.sh` enforces the same regex | TO VERIFY |
| Overlapping deploys racing on EC2 | `concurrency: group: lab22-deploy, cancel-in-progress: false` + `flock` in `deploy.sh` | TO VERIFY |
| Broken image taking down the app | Health loop in `deploy.sh` automatically rolls back to `previous_digest` | TO VERIFY |
