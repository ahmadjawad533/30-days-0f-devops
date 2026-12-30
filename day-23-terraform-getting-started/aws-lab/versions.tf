terraform {
  required_version = "@TF_VERSION@"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "@AWS_VERSION@"
    }
    random = {
      source  = "hashicorp/random"
      version = "@RANDOM_VERSION@"
    }
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      project = "30days-lab23"
    }
  }
}
