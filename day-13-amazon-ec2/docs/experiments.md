# Day 13 EC2 Lab Experiments

| ID | Claim | Experiment | Expected Result | Evidence (`outputs/`) | Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| E1 | Non-root identity active | `aws sts get-caller-identity` | Caller ARN does not end with `:root` | `01-caller.txt` | TO VERIFY |
| E2 | Host-key fingerprint matches console | Compare `get-console-output` fingerprint with `ssh-keygen -lf` | Fingerprints match before trusting host key | `03-host-key-verify.txt` | TO VERIFY |
| E3 | User-data ran and IMDSv2 works | SSH to instance; check `/var/tmp/lab13-ready` and IMDSv2 token query | Marker timestamp present; IMDSv2 returns metadata | `04-on-instance-checks.txt` | TO VERIFY |
| E4 | Instance role works without stored keys | Run `aws sts get-caller-identity` and `describe-availability-zones` on instance | Assumed `lab13-instance-role`; AZs returned | `04-on-instance-checks.txt` | TO VERIFY |
| E5 | Stop/start changes ephemeral public IP | Stop instance, start instance, compare public IP (redacted) | Public IP changes after stop/start | `05-stop-start-ip.txt` | TO VERIFY |
| E6 | Terminate deletes instance and root volume | Terminate instance, wait for `terminated`, check EBS volume state | Volume deleted; all `lab13-` objects `none remaining` | `06-cleanup-verify.txt` | TO VERIFY |
