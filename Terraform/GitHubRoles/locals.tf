locals {
  common_tags = {
    ManagedBy = "Terraform"
    Project   = "Self-Service-Platform"
  }

  # Website bucket ARN for each application.
  # Must match the InternalS3 module's naming: "<lowercase name>-s3".
  application_bucket_arns = { for name in keys(var.application) : name => "arn:aws:s3:::${lower(name)}-s3" }

  # Read-only plan role name for each application, derived from its deploy
  # role name: "github-rps-deploy-role" becomes "github-rps-plan-role".
  application_plan_role_names = { for name, app in var.application : name => replace(app.role_name, "-deploy-role", "-plan-role") }

  # Bucket settings Terraform reads when refreshing an S3 bucket.
  # Used by the plan roles, which only read.
  s3_bucket_read_actions = [
    "s3:ListBucket",
    "s3:GetBucketLocation",
    "s3:GetBucketVersioning",
    "s3:GetEncryptionConfiguration",
    "s3:GetBucketPublicAccessBlock",
    "s3:GetBucketOwnershipControls",
    "s3:GetBucketPolicy",
    "s3:GetBucketPolicyStatus",
    "s3:GetBucketTagging",
    "s3:GetBucketAcl",
    "s3:GetBucketCORS",
    "s3:GetBucketWebsite",
    "s3:GetBucketLogging",
    "s3:GetBucketRequestPayment",
    "s3:GetAccelerateConfiguration",
    "s3:GetBucketObjectLockConfiguration",
    "s3:GetLifecycleConfiguration",
    "s3:GetReplicationConfiguration"
  ]
}