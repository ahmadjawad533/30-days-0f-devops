# EC2 Instance Lifecycle & Billing Dimensions

Reference: https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/
Pricing reference: https://aws.amazon.com/ec2/pricing/

| Instance State | Compute Billed? | EBS Root Volume Billed? | Ephemeral Public IPv4 Retained? | Notes | Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `pending` | No (transitions to running) | Yes (once attached) | Assigned on launch | Booting and initializing | TO VERIFY |
| `running` | Yes (per-second / per-hour by instance type) | Yes | Yes | Active instance | TO VERIFY |
| `stopping` / `stopped` | No | Yes (storage continues to accrue) | Released (unless Elastic IP) | Re-starting assigns a new public IPv4 | TO VERIFY |
| `shutting-down` / `terminated` | No | No (if `DeleteOnTermination=true`) | Released | Instance and root volume removed | TO VERIFY |
