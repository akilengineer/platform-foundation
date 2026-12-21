data "aws_caller_identity" "current" {}

# Foundation deployment role policy
resource "aws_iam_role_policy" "foundation" {
  name = "foundation-deployment-policy"
  role = aws_iam_role.foundation.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      # Allow listing only Foundation Terraform state prefixes.
      {
        Effect = "Allow"
        Action = [
          "s3:ListBucket"
        ]
        Resource = [
          "arn:aws:s3:::${var.terraform_state_bucket}"
        ]
        Condition = {
          StringLike = {
            "s3:prefix" = [
              "platform-foundation/bootstrap/*",
              "platform-foundation/github-roles/*"
            ]
          }
        }
      },

      # Allow bucket-level checks without unrestricted object listing.
      {
        Effect = "Allow"
        Action = [
          "s3:ListBucket"
        ]
        Resource = [
          "arn:aws:s3:::${var.terraform_state_bucket}"
        ]
        Condition = {
          Null = {
            "s3:prefix" = "true"
          }
        }
      },

      # Allow reading the bucket's AWS region.
      {
        Effect = "Allow"
        Action = [
          "s3:GetBucketLocation"
        ]
        Resource = [
          "arn:aws:s3:::${var.terraform_state_bucket}"
        ]
      },

      # Allow access to Foundation Terraform state objects.
      {
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject"
        ]
        Resource = [
          "arn:aws:s3:::${var.terraform_state_bucket}/platform-foundation/bootstrap/*",
          "arn:aws:s3:::${var.terraform_state_bucket}/platform-foundation/github-roles/*"
        ]
      },

      # Allow reading the Terraform state bucket configuration.
      {
        Effect = "Allow"
        Action = [
          "s3:GetBucketAcl",
          "s3:GetBucketCORS",
          "s3:GetBucketWebsite",
          "s3:GetBucketVersioning",
          "s3:GetBucketLocation",
          "s3:GetBucketPolicy",
          "s3:GetBucketPolicyStatus",
          "s3:GetBucketTagging",
          "s3:GetBucketLogging",
          "s3:GetBucketRequestPayment",
          "s3:GetAccelerateConfiguration",
          "s3:GetEncryptionConfiguration",
          "s3:GetBucketPublicAccessBlock",
          "s3:GetBucketOwnershipControls",
          "s3:GetLifecycleConfiguration",
          "s3:GetReplicationConfiguration",
          "s3:GetBucketObjectLockConfiguration"
        ]
        Resource = [
          "arn:aws:s3:::${var.terraform_state_bucket}"
        ]
      },

      # Allow reading the existing GitHub OIDC provider.
      {
        Effect = "Allow"
        Action = [
          "iam:GetOpenIDConnectProvider"
        ]
        Resource = [
          var.oidc_provider_arn
        ]
      },

      # Allow reading the AWS Budget configuration.
      {
        Effect = "Allow"
        Action = [
          "budgets:ViewBudget",
          "budgets:ListTagsForResource"
        ]
        Resource = "*"
      },

      # Allow managing the Foundation role and the application deploy and
      # read-only plan roles.
      {
        Effect = "Allow"
        Action = [
          "iam:GetRole",
          "iam:ListAttachedRolePolicies",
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
          "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/github-*-deploy-role",
          "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/github-*-plan-role",
          "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/${var.foundation_role_name}"
        ]
      }
    ]
  })
}

# Application Terraform state permissions.
# Each application can only access its own state prefix.
resource "aws_iam_role_policy" "application_s3_state" {
  for_each = var.application

  name = "${each.value.role_name}-state-policy"
  role = aws_iam_role.application[each.key].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      # Allow listing only this application's state prefix.
      {
        Effect = "Allow"
        Action = [
          "s3:ListBucket"
        ]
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

      # Allow bucket-level checks without unrestricted object listing.
      {
        Effect = "Allow"
        Action = [
          "s3:ListBucket"
        ]
        Resource = "arn:aws:s3:::${var.terraform_state_bucket}"
        Condition = {
          Null = {
            "s3:prefix" = "true"
          }
        }
      },

      # Allow reading the bucket's AWS region.
      {
        Effect = "Allow"
        Action = [
          "s3:GetBucketLocation"
        ]
        Resource = "arn:aws:s3:::${var.terraform_state_bucket}"
      },

      # Allow access only to this application's state objects.
      {
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject"
        ]
        Resource = [
          "arn:aws:s3:::${var.terraform_state_bucket}/${each.key}/*",
          "arn:aws:s3:::${var.terraform_state_bucket}/${lower(each.key)}/*"
        ]
      }
    ]
  })
}

# Application infrastructure and deployment permissions.
# Each application receives permissions to provision and deploy its own website.
resource "aws_iam_role_policy" "application_infrastructure" {
  for_each = var.application

  name = "${each.value.role_name}-infrastructure-policy"
  role = aws_iam_role.application[each.key].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      # Create, refresh, update, and delete this application's website bucket.
      # Terraform reads every bucket setting on refresh, so the Get actions are
      # required even for settings the module does not configure.
      {
        Effect = "Allow"
        Action = [
          # Bucket lifecycle.
          "s3:CreateBucket",
          "s3:DeleteBucket",
          "s3:ListBucket",
          "s3:GetBucketLocation",

          # Settings the InternalS3 module manages.
          "s3:GetBucketVersioning",
          "s3:PutBucketVersioning",
          "s3:GetEncryptionConfiguration",
          "s3:PutEncryptionConfiguration",
          "s3:GetBucketPublicAccessBlock",
          "s3:PutBucketPublicAccessBlock",
          "s3:GetBucketOwnershipControls",
          "s3:PutBucketOwnershipControls",
          "s3:GetBucketPolicy",
          "s3:GetBucketPolicyStatus",
          "s3:PutBucketPolicy",
          "s3:DeleteBucketPolicy",
          "s3:GetBucketTagging",
          "s3:PutBucketTagging",

          # Settings Terraform only reads during refresh.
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
        Resource = local.application_bucket_arns[each.key]
      },

      # ACM certificate management in us-east-1.
      {
        Effect = "Allow"
        Action = [
          "acm:RequestCertificate",
          "acm:ListCertificates",
          "acm:DescribeCertificate",
          "acm:ListTagsForCertificate",
          "acm:AddTagsToCertificate",
          "acm:RemoveTagsFromCertificate",
          "acm:DeleteCertificate"
        ]
        Resource = "*"
      },

      # Route 53 hosted zone management.
      {
        Effect = "Allow"
        Action = [
          "route53:CreateHostedZone",
          "route53:ListHostedZones",
          "route53:ListHostedZonesByName",
          "route53:GetHostedZone",
          "route53:ListResourceRecordSets",
          "route53:ChangeTagsForResource",
          "route53:ListTagsForResource",
          "route53:DeleteHostedZone"
        ]
        Resource = "*"
      },

      # Route 53 record management.
      {
        Effect = "Allow"
        Action = [
          "route53:ChangeResourceRecordSets"
        ]
        Resource = "arn:aws:route53:::hostedzone/*"
      },

      # Route 53 change status.
      {
        Effect = "Allow"
        Action = [
          "route53:GetChange"
        ]
        Resource = "arn:aws:route53:::change/*"
      },

      # CloudFront distribution management.
      {
        Effect = "Allow"
        Action = [
          "cloudfront:CreateDistribution",
          "cloudfront:GetDistribution",
          "cloudfront:GetDistributionConfig",
          "cloudfront:UpdateDistribution",
          "cloudfront:DeleteDistribution",
          "cloudfront:ListDistributions",
          "cloudfront:TagResource",
          "cloudfront:UntagResource",
          "cloudfront:ListTagsForResource"
        ]
        Resource = "*"
      },

      # CloudFront Origin Access Control creation.
      {
        Effect = "Allow"
        Action = [
          "cloudfront:CreateOriginAccessControl"
        ]
        Resource = "*"
      },

      # CloudFront Origin Access Control management.
      {
        Effect = "Allow"
        Action = [
          "cloudfront:GetOriginAccessControl",
          "cloudfront:UpdateOriginAccessControl",
          "cloudfront:DeleteOriginAccessControl"
        ]
        Resource = "arn:aws:cloudfront::${data.aws_caller_identity.current.account_id}:origin-access-control/*"
      },

      # Read CloudFront Origin Access Controls and cache policies.
      {
        Effect = "Allow"
        Action = [
          "cloudfront:ListOriginAccessControls",
          "cloudfront:ListCachePolicies"
        ]
        Resource = "*"
      },

      # Read individual CloudFront cache policies.
      {
        Effect = "Allow"
        Action = [
          "cloudfront:GetCachePolicy"
        ]
        Resource = "*"
      },

      # Allow invalidating application CloudFront caches.
      {
        Effect = "Allow"
        Action = [
          "cloudfront:CreateInvalidation",
          "cloudfront:GetInvalidation",
          "cloudfront:ListInvalidations"
        ]
        Resource = "*"
      }
    ]
  })
}

# Website content deployment permissions.
# These permissions are separate from infrastructure provisioning.
resource "aws_iam_role_policy" "application_website_deployment" {
  for_each = var.application

  name = "${each.value.role_name}-website-deployment-policy"
  role = aws_iam_role.application[each.key].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      # Upload, update, list, and remove website content in this application's bucket.
      {
        Effect = "Allow"
        Action = [
          "s3:ListBucket"
        ]
        Resource = local.application_bucket_arns[each.key]
      },
      {
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject"
        ]
        Resource = "${local.application_bucket_arns[each.key]}/*"
      },

      # Invalidate this application's CloudFront cache after website deployment.
      {
        Effect = "Allow"
        Action = [
          "cloudfront:CreateInvalidation",
          "cloudfront:GetInvalidation",
          "cloudfront:ListInvalidations"
        ]
        Resource = "arn:aws:cloudfront::${data.aws_caller_identity.current.account_id}:distribution/*"
      }
    ]
  })
}