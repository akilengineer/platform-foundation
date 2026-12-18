
# Foundation deployment role trust policy
data "aws_iam_policy_document" "foundation_assume_role" {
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
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"

      # Only the apply job, which runs in the production environment, uses
      # this role. Each repository's production environment must allow only
      # the main branch. Plans use the read-only plan role (plan-roles.tf).
      values = [
        "repo:${var.github_org}@${var.github_owner_id}/${var.foundation_repository}@${var.foundation_repository_id}:environment:production"
      ]
    }
  }
}



# Application deployment role trust policies
data "aws_iam_policy_document" "application_assume_role" {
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
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"

      # Only the apply job, which runs in the production environment, uses
      # this role. Each repository's production environment must allow only
      # the main branch. Plans use the read-only plan role (plan-roles.tf).
      values = [
        "repo:${var.github_org}@${each.value.github_owner_id}/${each.key}@${each.value.repository_id}:environment:production"
      ]
    }
  }
}



# Foundation deployment role
resource "aws_iam_role" "foundation" {
  name               = var.foundation_role_name
  assume_role_policy = data.aws_iam_policy_document.foundation_assume_role.json

  tags = local.common_tags
}


# Application deployment roles
resource "aws_iam_role" "application" {
  for_each = var.application

  name               = each.value.role_name
  assume_role_policy = data.aws_iam_policy_document.application_assume_role[each.key].json

  tags = local.common_tags
}
