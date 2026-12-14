# VPC Anti-Patterns — NEVER APPLY THESE

1. `igw-in-main-route-table.txt` — Adding `0.0.0.0/0 -> igw` to the main route table makes every unassociated subnet public by accident.
2. `open-ssh-sg.json.txt` — Opening TCP 22 to `0.0.0.0/0` exposes SSH to the entire internet.
3. `overlapping-cidr.txt` — Choosing a VPC CIDR that overlaps an existing VPC blocks future peering/Transit Gateway routing.
4. `nat-left-running.txt` — Leaving a NAT Gateway and Elastic IP allocated after a lab accrues ongoing hourly charges.
5. `corrected-plan.txt` — Explicit route table associations, `/32` SSH, non-overlapping RFC 1918 CIDR, and deleting NAT/EIP first.
