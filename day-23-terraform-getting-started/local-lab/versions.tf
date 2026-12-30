terraform {
  required_version = "@TF_VERSION@"

  required_providers {
    random = {
      source  = "hashicorp/random"
      version = "@RANDOM_VERSION@"
    }
    local = {
      source  = "hashicorp/local"
      version = "@LOCAL_VERSION@"
    }
  }
}
