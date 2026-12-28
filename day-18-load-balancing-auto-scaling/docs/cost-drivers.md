# Day 18 Cost Drivers

Reference: https://aws.amazon.com/elasticloadbalancing/pricing/

| Resource | Billing Dimension | Notes | Status |
| :--- | :--- | :--- | :--- |
| Application Load Balancer | Hourly + LCU usage | Accrues per hour while ALB exists | TO VERIFY |
| EC2 Instances (ASG 2–3 instances) | Compute per second/hour + EBS root volumes | No NAT Gateway or EIP used | TO VERIFY |
| ACM Public Certificate (https mode) | Public certificates at no additional charge | DNS validation record must be removed after lab | TO VERIFY |
