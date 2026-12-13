output "project_id" {
  description = "The newly created project's ID. Export as TF_VAR_project_id for the other stacks (e.g. 1-base-network-and-compute)."
  value       = google_project.this.project_id
}

output "project_number" {
  value = google_project.this.number
}

output "state_bucket" {
  description = "Name of the remote state bucket, or null if create_state_bucket is false."
  value       = one(google_storage_bucket.state[*].name)
}
