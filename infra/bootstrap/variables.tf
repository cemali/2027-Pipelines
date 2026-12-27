variable "app_name" {
  description = "Prefix for every resource name. Must match app_name in infra/app."
  type        = string
  default     = "bluegreen-demo"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,17}$", var.app_name))
    error_message = "Use 2 to 18 lowercase letters, digits or hyphens. Load balancer names have a 32 character limit."
  }
}

variable "region" {
  description = "AWS region for every environment."
  type        = string
  default     = "us-east-1"
}

variable "environments" {
  description = "Environments that get their own deploy role."
  type        = set(string)
  default     = ["dev", "staging", "prod"]
}

variable "github_owner" {
  description = "GitHub user or organization that owns the repository."
  type        = string
}

variable "github_repository" {
  description = "Repository name, without the owner."
  type        = string
}

variable "github_owner_id" {
  description = "Numeric owner ID: gh api repos/OWNER/REPO --jq .owner.id. Null only for repositories still on the older OIDC subject format."
  type        = number
  default     = null
}

variable "github_repository_id" {
  description = "Numeric repository ID: gh api repos/OWNER/REPO --jq .id. Set it together with github_owner_id."
  type        = number
  default     = null

  validation {
    condition     = (var.github_repository_id == null) == (var.github_owner_id == null)
    error_message = "Set github_owner_id and github_repository_id together, or leave both null."
  }
}

variable "existing_oidc_provider_arn" {
  description = "ARN of the account's GitHub OIDC provider if it already has one. An account can hold only one."
  type        = string
  default     = null
}

variable "audit_log" {
  description = "Record AWS activity with CloudTrail and keep scan reports in S3. Free apart from storage if this is the account's first trail."
  type        = bool
  default     = false
}

variable "audit_retention_days" {
  description = "Days to keep the audit log and the scan reports."
  type        = number
  default     = 365
}
