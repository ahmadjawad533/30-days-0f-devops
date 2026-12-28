# Day 17 Experiments

| ID | Claim | Experiment | Expected Result | Evidence (`outputs/`) | Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| E1 | Flask + Gunicorn hardened behind Nginx | `remote-setup.sh` + `nginx -t` + `systemctl is-active` | Both services active, `nginx -t` ok | `02-setup.txt` | TO VERIFY |
| E2 | TLS configured via selected mode | `remote-tls.sh` (`selfsigned`, `staging`, or `production`) | HTTPS `/health` and `/version` return 200 | `03-tls-verify.txt` | TO VERIFY |
| E3 | Cleanup removes all `lab17-` AWS resources | Teardown VPC, SG, key pair, EC2 | `none remaining` | `04-cleanup-verify.txt` | TO VERIFY |
