# IAM Policy Types

Reference: https://docs.aws.amazon.com/IAM/latest/UserGuide/reference_policies_elements.html

| Type | Attached to | Grants or limits | Typical use | Status |
| :--- | :--- | :--- | :--- | :--- |
| Identity-based (Managed: AWS or Customer) | IAM users, groups, roles | Grants (or denies) | Reusable permissions across identities | TO VERIFY |
| Identity-based (Inline) | Single IAM user, group, or role | Grants (or denies) | Tightly coupled permissions for one entity | TO VERIFY |
| Resource-based | AWS resource (e.g., S3 bucket, KMS key) | Grants (or denies); includes `Principal` | Cross-account access or resource-level guardrails | TO VERIFY |
| Trust policy | IAM role (`AssumeRolePolicyDocument`) | Grants `sts:AssumeRole` (resource-based on the role) | Defines which principals may assume the role | TO VERIFY |
| Permissions boundary | IAM user or role | Limits only (never grants) | Delegated admin guardrails | TO VERIFY |
| Service Control Policy (SCP) | AWS Organizations root, OU, or account | Limits only (never grants) | Organization-wide Region or service guardrails | TO VERIFY |
| Session policy | Passed during `AssumeRole` / federation API call | Limits only (intersects with identity policy) | Narrowing a specific temporary session | TO VERIFY |
