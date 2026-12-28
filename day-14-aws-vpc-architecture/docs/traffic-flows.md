# Traffic Flows

Reference: https://docs.aws.amazon.com/vpc/latest/userguide/vpc-nat-gateway.html

| Flow | Path | Allowed By | Status |
| :--- | :--- | :--- | :--- |
| Admin SSH -> Public EC2 (T2/T3) | Laptop (`/32`) -> IGW -> `lab14-public-ec2` | `lab14-public-rt` + `lab14-public-ssh` (`/32` TCP 22) | TO VERIFY |
| ProxyJump SSH -> Private EC2 (T2/T3) | Laptop -> `lab14-public-ec2` -> `lab14-private-ec2` (local key, no agent forwarding) | `lab14-private-ssh` (TCP 22 from `lab14-public-ssh` SG) | TO VERIFY |
| Private EC2 outbound (T2) | `lab14-private-ec2` -> no internet route | Fails as expected (local-only route table) | TO VERIFY |
| Private EC2 outbound (T3) | `lab14-private-ec2` -> NAT Gateway (`lab14-public-a`) -> IGW -> Internet | `0.0.0.0/0 -> nat` in `lab14-private-rt` | TO VERIFY |
