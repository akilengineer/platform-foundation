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

output "foundation_plan_role_arn" {
  description = "Read-only plan role ARN for foundation GitHub Actions (AWS_PLAN_ROLE_ARN secret)"
  value       = aws_iam_role.foundation_plan.arn
}

output "application_plan_role_arns" {
  description = "Read-only plan role ARNs keyed by repository (AWS_PLAN_ROLE_ARN secret)"

  value = {
    for repository, role in aws_iam_role.application_plan :
    repository => role.arn
  }
}
