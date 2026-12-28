# Day 18 Anti-Patterns — NEVER APPLY THESE

1. `open-app-sg.json.txt` — Exposing backend app port 8080 to `0.0.0.0/0` instead of referencing `lab18-alb-sg`.
2. `ec2-health-check-only.txt` — Using `EC2` health checks instead of `ELB` health checks allows unhealthy apps to stay in service.
3. `zero-grace-period.txt` — Setting `HealthCheckGracePeriod` to 0s causes ASG to terminate instances before user-data finishes booting.
4. `corrected-alb-asg.txt` — ALB SG restricted to client `/32`, App SG restricted to ALB SG, `ELB` health checks with sufficient grace period, and reverse-order cleanup.
