# Runs against a fake AWS, so it needs no account and costs nothing.
mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
    }
  }
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{}"
    }
  }
}

variables {
  github_owner      = "example"
  github_repository = "example"
}

run "audit_log_is_off_by_default" {
  command = plan

  assert {
    condition     = length(aws_cloudtrail.audit) == 0 && length(aws_s3_bucket.audit) == 0
    error_message = "The audit log must stay off until someone asks for it."
  }
}

run "audit_log_covers_all_regions_and_a_year" {
  command = plan

  variables {
    audit_log = true
  }

  assert {
    condition     = aws_cloudtrail.audit[0].is_multi_region_trail && aws_cloudtrail.audit[0].enable_log_file_validation
    error_message = "The trail must cover every region and be able to show tampering."
  }

  assert {
    condition     = aws_s3_bucket_lifecycle_configuration.audit[0].rule[0].expiration[0].days == 365
    error_message = "Logs must be kept for a year unless told otherwise."
  }
}
