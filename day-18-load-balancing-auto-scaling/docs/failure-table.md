# Day 18 Failure & Recovery Table

| Failure Scenario | Expected Behavior | How Observed | Status |
| :--- | :--- | :--- | :--- |
| Direct access to backend instance | Blocked (private subnet + `lab18-app-sg` only accepts `lab18-alb-sg`) | No public IP on instances | TO VERIFY |
| `terminate-instance-in-auto-scaling-group` | ASG launches replacement instance to restore desired capacity | `describe-auto-scaling-groups` | TO VERIFY |
| `set-instance-health` Unhealthy | ELB/ASG replaces unhealthy instance after health check evaluation | `describe-auto-scaling-activities` | TO VERIFY |
| Manual scale-out / scale-in | Desired capacity changes between 2 and 3, then back to 2 | `count_responses.py` distribution | TO VERIFY |
