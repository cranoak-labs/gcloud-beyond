
locals {
  # Common resource tags/labels shared across all tofu stacks in this lab.
  common_labels = {
    repo = "gcloud-beyond"
    # google-project = "platform-eng-project-id"
    iac = "tofu"
    env = "demo"
  }

  #state_bucket_name = replace(local.common_labels.domain, ".", "-")
  state_bucket_name = "cranoak-org-tofu-state"
  project_name      = "cranoak-share-platform"
}

### Migrate state: tofu
# tofu init \
# -backend-config="bucket=cranoak-shared-platform-tofu-state" \
# -backend-config="prefix=0-create-project-shared"
# tofu init -migrate-state
# gcloud storage ls \
#   gs://cranoak-shared-platform-tofu-state



### UNCOMMENT AFTER CREATION 
terraform {
  backend "gcs" {
    bucket = "cranoak-org-tofu-state"
    prefix = "0-shared-platform-project/0-create-project-shared"
  }
}

# The remote state bucket for every other stack/project
# checkout only needs this stack's local state before switching the rest of
# the stacks to remote state.
resource "google_storage_bucket" "state" {
  #   count = var.create_state_bucket ? 1 : 0
  #name     = "cranoak-org-tofu-state"
  name    = local.state_bucket_name
  project = google_project.this.project_id

  #location = "US"
  location                    = var.state_bucket_location
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = false
  labels                      = local.common_labels

  versioning {
    enabled = true
  }
}

resource "google_project" "this" {
  #name       = "${var.project_domain}-${var.project_name_prefix}"
  name       = local.project_name
  project_id = local.project_name

  # The default is true which creates default network(vpc)
  #auto_create_network = true

  org_id    = var.folder_id == null ? var.org_id : null
  folder_id = var.folder_id

  billing_account = var.billing_account
  labels          = local.common_labels

  deletion_policy = "PREVENT"

  lifecycle {
    precondition {
      condition     = (var.org_id == null) != (var.folder_id == null)
      error_message = "Set exactly one of org_id or folder_id."
    }
  }
}

resource "google_project_service" "enabled" {
  for_each = toset(var.enabled_services)

  project = google_project.this.project_id
  service = each.value

  disable_dependent_services = false
  disable_on_destroy         = false
}
