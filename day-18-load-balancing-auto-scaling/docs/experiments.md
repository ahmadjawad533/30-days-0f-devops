# Day 18 Experiments

| ID | Claim | Experiment | Expected Result | Evidence (`outputs/`) | Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| E1 | ALB distributes across AZs | Run up to 30 sequential `curl` probes to ALB DNS, tally with `count_responses.py` | Responses split across >= 2 instances/AZs | `02-distribution.txt` | TO VERIFY |
| E2 | Backend has no public path | Check instances have no public IP | Empty `PublicIpAddress` | `03-no-public-path.txt` | TO VERIFY |
| E3 | ASG replaces terminated & unhealthy instances | `terminate-instance-in-auto-scaling-group` and `set-instance-health --health-status Unhealthy` | ASG restores desired capacity = 2 | `04-self-healing.txt` | TO VERIFY |
| E4 | Manual scale-out / scale-in + target tracking read-back | Scale desired 2 -> 3 -> 2; read back `ALBRequestCountPerTarget` policy | Capacity scales; policy attached | `05-scaling.txt` | TO VERIFY |
| E5 | Reverse-order cleanup leaves zero `lab18-` objects | Policy -> ASG -> listeners -> ALB -> TG -> LT -> ACM -> SGs -> network | `none remaining` | `06-cleanup-verify.txt` | TO VERIFY |
