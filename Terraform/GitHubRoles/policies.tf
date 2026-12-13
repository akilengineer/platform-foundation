data "aws_iam_policy_document" "foundation_permissions" {
  statement {
    sid    = "TerraformStateAccess"
    effect = "Allow"

    actions = [
      "s3:ListBucket",
      "s3:GetObject",
      "s3:PutObject",
      "s3:DeleteObject"
    ]

    resources = ["*"]
  }

  statement {
    sid    = "ManageFoundationIAM"
    effect = "Allow"

    actions = [
      "iam:CreateRole",
      "iam:UpdateRole",
      "iam:DeleteRole",
      "iam:GetRole",
      "iam:PassRole",
      "iam:PutRolePolicy",
      "iam:DeleteRolePolicy",
      "iam:AttachRolePolicy",
      "iam:DetachRolePolicy",
      "iam:GetRolePolicy",
      "iam:ListAttachedRolePolicies",
      "iam:TagRole",
      "iam:UntagRole"
    ]

    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "foundation_permissions" {
  name   = "foundation-terraform-permissions"
  role   = aws_iam_role.foundation.id
  policy = data.aws_iam_policy_document.foundation_permissions.json
}

data "aws_iam_policy_document" "application_permissions" {
  statement {
    sid    = "TerraformStateAccess"
    effect = "Allow"

    actions = [
      "s3:ListBucket",
      "s3:GetObject",
      "s3:PutObject"
    ]

    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "application_permissions" {
  name   = "application-terraform-permissions"
  role   = aws_iam_role.application.id
  policy = data.aws_iam_policy_document.application_permissions.json
}