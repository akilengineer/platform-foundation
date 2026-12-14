
data "aws_iam_policy_document" "foundation_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [var.github_oidc_provider_arn]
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
        "repo:${var.github_org}/${var.foundation_repository}:*"
      ]
    }
  }
}

data "aws_iam_policy_document" "application_assume_role" {
  for_each = var.application

  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [var.github_oidc_provider_arn]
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
        "repo:${var.github_org}/${each.key}:*"
      ]
    }
  }
}

resource "aws_iam_role" "foundation" {
  name               = var.foundation_role_name
  assume_role_policy = data.aws_iam_policy_document.foundation_assume_role.json

  tags = local.common_tags
}

resource "aws_iam_role" "application" {
  for_each = var.application

  name               = each.value.role_name
  assume_role_policy = data.aws_iam_policy_document.application_assume_role[each.key].json

  tags = local.common_tags
}
