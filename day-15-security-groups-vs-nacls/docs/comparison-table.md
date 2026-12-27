# Security Groups vs. Network ACLs Comparison

References:
- https://docs.aws.amazon.com/vpc/latest/userguide/security-groups.html
- https://docs.aws.amazon.com/vpc/latest/userguide/vpc-network-acls.html

| Dimension | Security Group (SG) | Network ACL (NACL) | Status |
| :--- | :--- | :--- | :--- |
| Scope | Attached to an instance network interface (ENI) | Attached to one or more subnets | TO VERIFY |
| Statefulness | Stateful (return traffic for an allowed inbound flow is automatically permitted) | Stateless (return traffic must be explicitly allowed in outbound/inbound rules) | TO VERIFY |
| Rule types | Allow rules only (implicit deny if nothing matches) | Explicit Allow and Deny rules | TO VERIFY |
| Evaluation order | All rules evaluated together before deciding | Evaluated strictly in ascending rule-number order; stops at first match | TO VERIFY |
| Source/destination targets | CIDRs or other Security Group IDs | CIDRs only (no SG references) | TO VERIFY |
| Default behavior | New custom SG denies all inbound, allows all outbound; default VPC SG allows self + all outbound | Default NACL allows all inbound and outbound; new custom NACL denies all until rules are added | TO VERIFY |
