variable "aws_region" {
  description = "AWS region for platform foundation resources"
  type        = string
  default     = "us-east-1"
}

variable "state_bucket_name" {
  description = "Globally unique S3 bucket name for Terraform state"
  type        = string
}

variable "monthly_budget_limit" {
  description = "Monthly spend budget"
  type        = number
}

variable "budget_alert_email" {
  description = "Email address receiving AWS budget notifications"
  type        = string
}

variable "environment" {
  type    = string
  default = "project"
}