# Day 14 VPC Lab Experiments

| ID | Tier | Claim | Experiment | Expected Result | Evidence (`outputs/`) | Status |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| E1 | T1 | Custom VPC + 4 subnets + explicit route tables created | Create `lab14-vpc`, 4 `/24` subnets, IGW, `public-rt`, `private-rt`; leave main RT untouched | Explicit associations verified; DNS support & hostnames enabled | `02-network-t1.txt` | TO VERIFY |
| E2 | T2 | Private instance reachable only via ProxyJump | SSH `ProxyJump` from laptop to `lab14-private-ec2` (no public IP) | Connects cleanly without agent forwarding | `03-compute-t2.txt` | TO VERIFY |
| E3 | T3 | NAT Gateway enables private outbound, then deletes cleanly | Add EIP + NAT + route, test outbound from private, delete NAT + EIP first | Outbound succeeds with NAT, then NAT & EIP removed | `04-nat-t3.txt` | TO VERIFY |
| E4 | All | Cleanup leaves zero `lab14-` resources | Run teardown and verify all `lab14-` objects | `none remaining` | `05-cleanup-verify.txt` | TO VERIFY |
