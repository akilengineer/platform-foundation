locals {
  common_tags = {
    ManagedBy = "Terraform"
    Project   = "Self-Service-Platform"
  }

  # Website bucket ARN for each application.
  # Must match the InternalS3 module's naming: "<lowercase name>-s3".
  application_bucket_arns = { for name in keys(var.application) : name => "arn:aws:s3:::${lower(name)}-s3" }
}