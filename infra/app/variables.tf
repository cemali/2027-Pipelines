variable "app_name" {
  description = "Prefix for every resource name. Must match app_name in infra/bootstrap."
  type        = string
  default     = "bluegreen-demo"
}

variable "region" {
  description = "AWS region."
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment name."
  type        = string

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Use dev, staging or prod."
  }
}

variable "image" {
  description = "Image to run, pinned by digest so every environment runs identical bytes."
  type        = string

  validation {
    condition     = can(regex("@sha256:[0-9a-f]{64}$", var.image))
    error_message = "Give the image as repository@sha256:digest. Tags are not accepted."
  }
}

variable "app_version" {
  description = "Version the image reports at /version."
  type        = string
}

variable "color" {
  description = "Color this release will run as. Only a label for the web page: ECS decides where traffic goes."
  type        = string
  default     = "blue"

  validation {
    condition     = contains(["blue", "green"], var.color)
    error_message = "Use blue or green."
  }
}

variable "simulate_failure" {
  description = "Break the home page on purpose, to rehearse a rollback. Refused in prod."
  type        = bool
  default     = false

  validation {
    condition     = !(var.simulate_failure && var.environment == "prod")
    error_message = "simulate_failure is not allowed in prod."
  }
}

variable "vpc_cidr" {
  description = "Address range. Keep environments distinct so they can be peered later."
  type        = string
}

variable "private_tasks" {
  description = "Run containers in private subnets behind a NAT gateway, which adds about 33 USD a month."
  type        = bool
}

variable "task_count" {
  description = "Containers to run. A release briefly runs twice as many."
  type        = number
}

variable "bake_minutes" {
  description = "How long the old version stays running after the traffic switch, ready for an instant rollback."
  type        = number
}

variable "certificate_arn" {
  description = "ACM certificate for HTTPS. Without one the site is served over plain HTTP."
  type        = string
  default     = null
}

variable "domain_name" {
  description = "Domain that points at the load balancer and that the certificate covers. Needed with certificate_arn."
  type        = string
  default     = null

  validation {
    condition     = (var.domain_name == null) == (var.certificate_arn == null)
    error_message = "Set certificate_arn and domain_name together, or leave both out."
  }
}

variable "log_retention_days" {
  description = "Days to keep container logs."
  type        = number
  default     = 14
}
