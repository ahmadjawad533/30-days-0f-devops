# Route Tables Design

Reference: https://docs.aws.amazon.com/vpc/latest/userguide/VPC_Route_Tables.html

| Route Table | Associated Subnets | Routes | Notes | Status |
| :--- | :--- | :--- | :--- | :--- |
| Main route table (default) | None (untouched) | VPC local CIDR -> `local` | Left private; never add `0.0.0.0/0 -> igw` here | TO VERIFY |
| `lab14-public-rt` | `lab14-public-a`, `lab14-public-b` | VPC local -> `local`; `0.0.0.0/0` -> `lab14-igw` | Explicit subnet associations | TO VERIFY |
| `lab14-private-rt` | `lab14-private-a`, `lab14-private-b` | VPC local -> `local` (T1/T2); `0.0.0.0/0` -> NAT Gateway (T3 only, removed first) | Explicit subnet associations | TO VERIFY |
