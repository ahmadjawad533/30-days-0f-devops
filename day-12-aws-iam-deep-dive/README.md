# Day 12: AWS IAM Deep Dive — Understanding Roles, Policies and Least Privilege

## Purpose

Explore AWS Identity and Access Management (IAM) by inspecting policy anatomy, auditing least-privilege templates locally, assuming a narrowly scoped role with temporary STS credentials, observing implicit vs. explicit deny, and cleaning up all lab objects.

## Cost and Safety Statement

- **Billable resources**: None. IAM is documented as free to use, and this lab creates IAM objects only (`lab12-ec2-describe-az`, `lab12-ec2-readonly-auditor`, `lab12-region-lock`). Still, confirm on the AWS Billing pages the next day. **Budgets alert and do not stop spending.**
- **Execution boundary**: The agent never runs `aws`, `terraform`, `docker`, or network commands and never reads credentials. You run `iam-lab/run-iam-lab.sh` yourself using a non-root identity.
- **Exposure**: Nothing is opened to the world (`0.0.0.0/0` is not used). No IAM users, groups, or access keys are created.
- **Time box and cleanup**: `run-iam-lab.sh` enforces `LAB12_MAX_MINUTES` and runs cleanup on exit, interrupt, error, or timeout. `iam-lab/cleanup-iam-lab.sh` is also provided for manual cleanup.

## Prerequisites

- AWS account with root MFA and a billing alert configured (Day 11).
- Non-root AWS identity with permissions to create/delete IAM roles and policies and call `sts:AssumeRole` (see [docs/non-root-identity-checklist.md](docs/non-root-identity-checklist.md)).
- AWS CLI installed locally following the official guide: https://docs.aws.amazon.com/cli/
- `python3` (standard library) and `bash` for local static checks.

## Ordered Steps

1. Read [docs/policy-evaluation.md](docs/policy-evaluation.md), [docs/policy-types-table.md](docs/policy-types-table.md), and [docs/identity-choice-table.md](docs/identity-choice-table.md).
2. Review `policies/` and `anti-patterns/` (never apply anything in `anti-patterns/`).
3. Run local static checks:
   ```bash
   cd day-12-aws-iam-deep-dive
   ./static-checks.sh
   ```
4. Review `iam-lab/run-iam-lab.sh` and `iam-lab/cleanup-iam-lab.sh` line by line.
5. Export required variables and run the IAM lab:
   ```bash
   export LAB12_REGION="us-east-1"
   export LAB12_MAX_MINUTES="10"
   ./iam-lab/run-iam-lab.sh
   ```
6. Review `outputs/` for any unredacted identifiers, run `./iam-lab/cleanup-iam-lab.sh` if needed, and verify `outputs/08-cleanup-verify.txt` shows `none remaining`.

## Experiments

See [docs/experiments.md](docs/experiments.md) and [docs/cost-and-cleanup-checklist.md](docs/cost-and-cleanup-checklist.md).

| ID | Claim | Experiment | Evidence |
| :--- | :--- | :--- | :--- |
| E1 | Non-root identity active | `aws sts get-caller-identity` | `outputs/01-caller-and-version.txt` |
| E2 | Role & narrow policy created | Create `lab12-ec2-readonly-auditor` + `lab12-ec2-describe-az` | `outputs/02-create-policy.txt`, `outputs/03-create-role.txt` |
| E3 | Temporary credentials work | `sts:AssumeRole` in subshell + `describe-availability-zones` | `outputs/04-assume-role-tests.txt` |
| E4 | Unrelated actions denied | `ec2:DescribeInstances` and `iam:ListRoles` | `outputs/04-assume-role-tests.txt` |
| E5 | Policy simulator confirms implicit deny | `aws iam simulate-principal-policy` | `outputs/05-policy-simulator.txt` |
| E6 | Explicit deny overrides allow | Attach `lab12-region-lock` and test second Region | `outputs/06-explicit-deny.txt` |
| E7 | Access Analyzer validates policy | `aws accessanalyzer validate-policy` | `outputs/07-validate-policy.txt` |
| E8 | Cleanup removes all `lab12-` objects | Verify `NoSuchEntity` | `outputs/08-cleanup-verify.txt` |

## Before You Publish

Review every file in `outputs/` before committing to confirm there are no account IDs, ARNs, session names, user/role names of your own identity, access keys, or session tokens.

## References

- IAM User Guide: https://docs.aws.amazon.com/IAM/latest/UserGuide/
- IAM Best Practices: https://docs.aws.amazon.com/IAM/latest/UserGuide/best-practices.html
- Policy Evaluation Logic: https://docs.aws.amazon.com/IAM/latest/UserGuide/reference_policies_evaluation-logic.html
- Service Authorization Reference: https://docs.aws.amazon.com/service-authorization/latest/reference/

Article: [link TBD]
