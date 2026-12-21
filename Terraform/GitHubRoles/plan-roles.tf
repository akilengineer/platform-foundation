# Read-only plan roles.
#
# The plan job in terraform-deploy.yml only needs to read AWS and the
# Terraform state, so it uses these roles instead of the deploy roles.
# They trust any branch and pull requests, so plans can run before a merge.
# They can never create, change or delete anything, so a workflow edited on
# a branch gains read access only. The plan job must run with -lock=false,
# because these roles cannot write the state lock file.


# Foundation plan role trust policy
data "aws_iam_policy_document" "foundation_plan_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [var.oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"

      values = [
        "repo:${var.github_org}@${var.github_owner_id}/${var.foundation_repository}@${var.foundation_repository_id}:ref:refs/heads/*",
        "repo:${var.github_org}@${var.github_owner_id}/${var.foundation_repository}@${var.foundation_repository_id}:pull_request"
      ]
    }
  }
}

# Application plan role trust policies
data "aws_iam_policy_document" "application_plan_assume_role" {
  for_each = var.application

  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [var.oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"

      values = [
        "repo:${var.github_org}@${each.value.github_owner_id}/${each.key}@${each.value.repository_id}:ref:refs/heads/*",
        "repo:${var.github_org}@${each.value.github_owner_id}/${each.key}@${each.value.repository_id}:pull_request"
      ]
    }
  }
}


# Foundation plan role
resource "aws_iam_role" "foundation_plan" {
  name               = var.foundation_plan_role_name
  assume_role_policy = data.aws_iam_policy_document.foundation_plan_assume_role.json

  tags = local.common_tags
}

# Application plan roles
resource "aws_iam_role" "application_plan" {
  for_each = var.application

  name               = local.application_plan_role_names[each.key]
  assume_role_policy = data.aws_iam_policy_document.application_plan_assume_role[each.key].json

  tags = local.common_tags
}


# Foundation plan role policy: read the Bootstrap and GitHub Roles state and
# every resource those two configurations manage.
resource "aws_iam_role_policy" "foundation_plan" {
  name = "foundation-plan-policy"
  role = aws_iam_role.foundation_plan.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      # List only the Foundation state prefixes.
      {
        Effect   = "Allow"
        Action   = ["s3:ListBucket"]
        Resource = "arn:aws:s3:::${var.terraform_state_bucket}"
        Condition = {
          StringLike = {
            "s3:prefix" = [
              "platform-foundation/bootstrap/*",
              "platform-foundation/github-roles/*"
            ]
          }
        }
      },

      # Read the Foundation state files. No write: plans run with -lock=false.
      {
        Effect = "Allow"
        Action = ["s3:GetObject"]
        Resource = [
          "arn:aws:s3:::${var.terraform_state_bucket}/platform-foundation/bootstrap/*",
          "arn:aws:s3:::${var.terraform_state_bucket}/platform-foundation/github-roles/*"
        ]
      },

      # Read the state bucket's settings (managed by Bootstrap).
      # ListBucket here only covers requests with no prefix.
      {
        Effect   = "Allow"
        Action   = local.s3_bucket_read_actions
        Resource = "arn:aws:s3:::${var.terraform_state_bucket}"
        Condition = {
          Null = {
            "s3:prefix" = "true"
          }
        }
      },

      # Read the GitHub OIDC provider (managed by Bootstrap).
      {
        Effect   = "Allow"
        Action   = ["iam:GetOpenIDConnectProvider"]
        Resource = var.oidc_provider_arn
      },

      # Read the AWS Budget (managed by Bootstrap).
      {
        Effect = "Allow"
        Action = [
          "budgets:ViewBudget",
          "budgets:ListTagsForResource"
        ]
        Resource = "*"
      },

      # Read the roles and inline policies managed by GitHub Roles.
      {
        Effect = "Allow"
        Action = [
          "iam:GetRole",
          "iam:GetRolePolicy",
          "iam:ListRolePolicies",
          "iam:ListAttachedRolePolicies",
          "iam:ListRoleTags"
        ]
        Resource = [
          "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/github-*-deploy-role",
          "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/github-*-plan-role",
          "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/${var.foundation_role_name}"
        ]
      }
    ]
  })
}

# Application plan role policy: read this application's state and the
# resources its Terraform manages.
resource "aws_iam_role_policy" "application_plan" {
  for_each = var.application

  name = "${local.application_plan_role_names[each.key]}-policy"
  role = aws_iam_role.application_plan[each.key].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      # List only this application's state prefix.
      {
        Effect   = "Allow"
        Action   = ["s3:ListBucket"]
        Resource = "arn:aws:s3:::${var.terraform_state_bucket}"
        Condition = {
          StringLike = {
            "s3:prefix" = [
              each.key,
              "${each.key}/*",
              lower(each.key),
              "${lower(each.key)}/*"
            ]
          }
        }
      },

      # Bucket-level checks Terraform makes when it connects to the backend.
      {
        Effect = "Allow"
        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation"
        ]
        Resource = "arn:aws:s3:::${var.terraform_state_bucket}"
        Condition = {
          Null = {
            "s3:prefix" = "true"
          }
        }
      },

      # Read this application's state file. No write: plans run with -lock=false.
      {
        Effect = "Allow"
        Action = ["s3:GetObject"]
        Resource = [
          "arn:aws:s3:::${var.terraform_state_bucket}/${each.key}/*",
          "arn:aws:s3:::${var.terraform_state_bucket}/${lower(each.key)}/*"
        ]
      },

      # Read this application's website bucket settings (not its objects).
      {
        Effect   = "Allow"
        Action   = local.s3_bucket_read_actions
        Resource = local.application_bucket_arns[each.key]
      },

      # Read ACM certificates.
      {
        Effect = "Allow"
        Action = [
          "acm:ListCertificates",
          "acm:DescribeCertificate",
          "acm:ListTagsForCertificate"
        ]
        Resource = "*"
      },

      # Read Route 53 hosted zones and records.
      {
        Effect = "Allow"
        Action = [
          "route53:ListHostedZones",
          "route53:ListHostedZonesByName",
          "route53:GetHostedZone",
          "route53:ListResourceRecordSets",
          "route53:ListTagsForResource",
          "route53:GetChange"
        ]
        Resource = "*"
      },

      # Read CloudFront distributions, origin access controls and cache policies.
      {
        Effect = "Allow"
        Action = [
          "cloudfront:GetDistribution",
          "cloudfront:GetDistributionConfig",
          "cloudfront:ListDistributions",
          "cloudfront:ListTagsForResource",
          "cloudfront:GetOriginAccessControl",
          "cloudfront:ListOriginAccessControls",
          "cloudfront:ListCachePolicies",
          "cloudfront:GetCachePolicy"
        ]
        Resource = "*"
      }
    ]
  })
}
