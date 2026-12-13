mock_provider "google" {}
mock_provider "random" {}

# The mocked random provider does not produce a real hex string, which fails
# the google_project project_id format validation. Pin it to a valid value.
override_resource {
  target = random_id.project_suffix
  values = {
    hex = "ab12"
  }
}

variables {
  billing_account = "000000-111111-222222"
}

run "creates_project_and_state_bucket_by_default" {
  variables {
    org_id = "123456789012"
  }

  assert {
    condition     = output.project_id != null
    error_message = "The apply must produce a project_id output."
  }

  assert {
    condition     = output.state_bucket != null
    error_message = "The state bucket must be created by default."
  }
}

run "state_bucket_is_opt_out" {
  command = plan

  variables {
    org_id              = "123456789012"
    create_state_bucket = false
  }

  assert {
    condition     = output.state_bucket == null
    error_message = "Disabling create_state_bucket must not create a bucket."
  }
}

run "reject_project_without_exactly_one_parent" {
  command = plan

  expect_failures = [google_project.this]
}
