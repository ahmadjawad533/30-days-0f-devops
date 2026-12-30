variable "aws_region" {
  type        = string
  description = "AWS Region for Day 23 S3 bucket (no default)."

  validation {
    condition     = can(regex("^[a-z]{2}(-[a-z]+)+-[0-9]+$", var.aws_region))
    error_message = "aws_region must be a valid AWS Region code (e.g. us-east-1)."
  }
}
