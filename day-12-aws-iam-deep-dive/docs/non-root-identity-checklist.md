# Non-Root Identity Console Checklist

References:
- Root user best practices: https://docs.aws.amazon.com/IAM/latest/UserGuide/root-user-best-practices.html
- IAM best practices: https://docs.aws.amazon.com/IAM/latest/UserGuide/best-practices.html
- IAM Identity Center: https://docs.aws.amazon.com/singlesignon/latest/userguide/

Note: This step modifies your AWS account in the Console. Do not create root access keys.

- [ ] Sign in to the AWS Management Console as the root user once (confirm MFA is enabled on root).
- [ ] Confirm no root access keys exist.
- [ ] Create a non-root identity for daily CLI/console work (IAM Identity Center user per current AWS guidance, or a single dedicated IAM user for a personal learning account).
- [ ] Enable MFA on the non-root identity immediately.
- [ ] Sign out of the root user session.
- [ ] Sign in as the non-root identity and verify console access.
- [ ] Configure the AWS CLI for the non-root identity (prefer temporary credentials / SSO session; avoid long-term keys where possible).
- [ ] Verify the CLI identity with `aws sts get-caller-identity` and confirm the ARN does not end with `:root`.
- [ ] Stop using the root user for daily operations.
