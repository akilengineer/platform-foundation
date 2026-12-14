
data "aws_caller_identity" "current" {}

# Foundation deployment role policy
resource "aws_iam_role_policy" "foundation" {
  name = "foundation-deployment-policy"
  role = aws_iam_role.foundation.id

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:ListBucket"
        ]
        Resource = [
          "arn:aws:s3:::platform-foundation-tfstate-proj"
        ]
        Condition = {
          StringLike = {
            "s3:prefix" = [
              "platform-foundation/github-roles/*"
            ]
          }
        }
      },
      {
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject"
        ]
        Resource = [
          "arn:aws:s3:::platform-foundation-tfstate-proj/platform-foundation/github-roles/*"
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "iam:GetRole",
          "iam:CreateRole",
          "iam:DeleteRole",
          "iam:UpdateAssumeRolePolicy",
          "iam:PutRolePolicy",
          "iam:GetRolePolicy",
          "iam:DeleteRolePolicy",
          "iam:ListRolePolicies",
          "iam:ListRoleTags",
          "iam:TagRole",
          "iam:UntagRole"
        ]
        Resource = [
          "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/github-*-deploy-role"
        ]
      }
    ]
  })
}
