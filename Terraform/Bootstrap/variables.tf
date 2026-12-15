variable "aws_region" {
  description = "AWS region for platform foundation resources"
  type        = string
  default     = "us-east-1"
}

variable "budget_alert_email" {
  description = "Email address receiving AWS budget notifications"
  type        = string
}

variable "environment" {
  description = "Deployment environment used for resource naming and tagging."
  type        = string
  default     = "project"
}