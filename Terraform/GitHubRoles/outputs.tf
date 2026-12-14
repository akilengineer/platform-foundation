output "foundation_role_arn" {
  description = "IAM role ARN for foundation GitHub Actions"
  value       = aws_iam_role.foundation.arn
}

output "application_role_arns" {
  description = "Application deployment role ARNs keyed by repository"

  value = {
    for repository, role in aws_iam_role.application :
    repository => role.arn
  }
}