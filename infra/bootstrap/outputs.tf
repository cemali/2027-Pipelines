output "github_repository_variables" {
  description = "Repository variables to set in GitHub."
  value = merge(
    {
      AWS_REGION         = var.region
      AWS_BUILD_ROLE_ARN = aws_iam_role.build.arn
      AWS_PLAN_ROLE_ARN  = aws_iam_role.plan.arn
      ECR_REPOSITORY_URL = aws_ecr_repository.app.repository_url
      TF_STATE_BUCKET    = aws_s3_bucket.state.bucket
    },
    var.audit_log ? { AUDIT_BUCKET = aws_s3_bucket.audit[0].bucket } : {},
  )
}

output "github_environment_variables" {
  description = "AWS_DEPLOY_ROLE_ARN to set in each GitHub environment."
  value       = { for env, role in aws_iam_role.deploy : env => role.arn }
}
