
variable "aws_region" {
  description = "AWS region for the GitHub roles infrastructure"
  type        = string
  default     = "us-east-1"
}

variable "github_org" {
  description = "GitHub organization name"
  type        = string
}

variable "oidc_provider_arn" {
  description = "ARN of the GitHub Actions OIDC provider created by Bootstrap"
  type        = string
}

variable "foundation_repository" {
  description = "GitHub repository authorized to deploy Foundation infrastructure"
  type        = string
}

variable "application" {
  description = "Application repositories and their deployment role configuration"

  type = map(object({
    role_name       = string
    repository_id   = string
    github_owner_id = string
  }))

  # The plan role name is derived from the deploy role name, and the
  # Foundation role can only manage roles named github-*-deploy-role.
  validation {
    condition     = alltrue([for app in values(var.application) : can(regex("^github-.+-deploy-role$", app.role_name))])
    error_message = "Each application role_name must look like github-<name>-deploy-role."
  }
}

variable "foundation_role_name" {
  description = "Name of the Foundation deployment IAM role"
  type        = string
  default     = "github-foundation-deploy-role"
}

variable "github_owner_id" {
  description = "Immutable GitHub owner ID"
  type        = string
}

variable "foundation_repository_id" {
  description = "Immutable GitHub repository ID"
  type        = string
}

variable "terraform_state_bucket" {
  description = "S3 bucket used for Terraform remote state"
  type        = string
}

variable "foundation_plan_role_name" {
  description = "Name of the Foundation read-only plan IAM role"
  type        = string
  default     = "github-foundation-plan-role"
}
