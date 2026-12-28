# Day 12 IAM Lab Experiments

| ID | Claim | Experiment | Expected Result | Evidence (`outputs/`) | Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| E1 | Non-root identity is active | `aws sts get-caller-identity` | Caller ARN does not end with `:root` | `01-caller-and-version.txt` | TO VERIFY |
| E2 | Role trusts account and has narrow policy | Create `lab12-ec2-readonly-auditor` with `lab12-ec2-describe-az` | Role created, policy attached, trust policy shows `@ACCOUNT_ID@:root` | `02-create-policy.txt`, `03-create-role.txt` | TO VERIFY |
| E3 | `AssumeRole` issues temporary credentials | `aws sts assume-role` into subshell env, then `get-caller-identity` | Caller type is assumed role `lab12-ec2-readonly-auditor` | `04-assume-role-tests.txt` | TO VERIFY |
| E4 | Narrow allow works; unrelated actions denied | Run `describe-availability-zones` (allowed), `describe-instances` (denied), `iam list-roles` (denied) | AZs succeed; `describe-instances` and `list-roles` return `AccessDenied` | `04-assume-role-tests.txt` | TO VERIFY |
| E5 | Policy simulator confirms implicit deny | `aws iam simulate-principal-policy` on `DescribeAvailabilityZones`, `DescribeInstances`, `RunInstances` | Allowed for `DescribeAvailabilityZones`, `implicitDeny` for the others | `05-policy-simulator.txt` | TO VERIFY |
| E6 | Explicit deny overrides allow | Attach inline `lab12-region-lock`; test `LAB12_REGION` vs a second Region | `LAB12_REGION` succeeds; second Region fails with explicit deny | `06-explicit-deny.txt` | TO VERIFY |
| E7 | Access Analyzer validates policy without an analyzer | `aws accessanalyzer validate-policy --policy-type IDENTITY_POLICY` | Findings summary (or recorded skip reason) | `07-validate-policy.txt` | TO VERIFY |
| E8 | Cleanup removes all `lab12-` IAM objects | Delete inline policy, detach & delete managed policy, delete role, verify `NoSuchEntity` | All `lab12-` objects report `none remaining` | `08-cleanup-verify.txt` | TO VERIFY |
