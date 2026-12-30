# Terraform Anti-Patterns — NEVER APPLY THESE

1. `provider-with-profile.tf.txt` — Hardcoding `profile` or credentials in `provider "aws"`.
2. `null-resource-provisioner.tf.txt` — Using `null_resource` and `local-exec` provisioners.
3. `output-account-arn.tf.txt` — Exposing account IDs or ARNs in `outputs.tf`.
4. `corrected-provider.tf.txt` — Clean provider block with `default_tags` and no embedded credentials.
