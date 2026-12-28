# Subnet Plan Template

Reference: https://docs.aws.amazon.com/vpc/latest/userguide/vpc-cidr-blocks.html

| Subnet Name | Tier | Availability Zone | CIDR Block | Route Table | Public IP on Launch | Status |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `lab14-public-a` | Public | AZ 1 | Computed `/24` #1 | `lab14-public-rt` | No (explicit per instance if needed) | TO VERIFY |
| `lab14-public-b` | Public | AZ 2 | Computed `/24` #2 | `lab14-public-rt` | No | TO VERIFY |
| `lab14-private-a` | Private | AZ 1 | Computed `/24` #3 | `lab14-private-rt` | No | TO VERIFY |
| `lab14-private-b` | Private | AZ 2 | Computed `/24` #4 | `lab14-private-rt` | No | TO VERIFY |
