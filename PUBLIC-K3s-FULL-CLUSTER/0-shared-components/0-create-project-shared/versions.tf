terraform {
  required_version = ">= 1.9.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 5.0, < 8.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.6, < 4.0"
    }
  }

  # Deliberately no remote backend here: this stack creates the project (and,
  # optionally, the GCS bucket other stacks use as remote state). Nothing it
  # manages can host its own state until after the first local-state apply.
  # See GCLOUD_TOFU_GUIDE.md for the optional migration to a remote backend
  # once the bucket exists.
}

provider "google" {}
