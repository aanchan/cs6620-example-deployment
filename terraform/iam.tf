# ---------------------------------------------------------------
# EC2 Instance Role
# ---------------------------------------------------------------

resource "aws_iam_role" "ec2" {
  name = "nemo-decoder-ec2-role-${var.environment}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })

  tags = { Name = "nemo-decoder-ec2-role-${var.environment}" }
}

resource "aws_iam_role_policy_attachment" "ec2_ssm" {
  role       = aws_iam_role.ec2.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy" "ec2_s3_models" {
  name = "S3ModelAccess"
  role = aws_iam_role.ec2.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = ["s3:GetObject", "s3:ListBucket"]
      Resource = [
        data.aws_s3_bucket.models.arn,
        "${data.aws_s3_bucket.models.arn}/*"
      ]
    }]
  })
}

resource "aws_iam_instance_profile" "ec2" {
  name = "nemo-decoder-ec2-profile-${var.environment}"
  role = aws_iam_role.ec2.name
}

# ---------------------------------------------------------------
# GitHub Actions Role — Backend
# Scoped to the deploy_branch of the backend repo
# ---------------------------------------------------------------

resource "aws_iam_role" "github_backend" {
  name = "GitHubActions-NemoDecoder-${var.environment}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Federated = data.aws_iam_openid_connect_provider.github.arn
      }
      Action = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
        }
        StringLike = {
          "token.actions.githubusercontent.com:sub" = "repo:${var.github_org}/${var.backend_repo}:ref:refs/heads/${var.deploy_branch}"
        }
      }
    }]
  })

  tags = { Name = "GitHubActions-NemoDecoder-${var.environment}" }
}

resource "aws_iam_role_policy" "github_backend" {
  name = "BackendDeployPolicy"
  role = aws_iam_role.github_backend.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["ssm:SendCommand", "ssm:GetCommandInvocation"]
        Resource = "*"
      },
      {
        Effect   = "Allow"
        Action   = ["ec2:DescribeInstances", "ec2:DescribeInstanceStatus"]
        Resource = "*"
      },
      {
        Effect   = "Allow"
        Action   = ["elasticloadbalancing:DescribeTargetHealth"]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = ["s3:GetObject", "s3:ListBucket", "s3:PutObject"]
        Resource = [
          data.aws_s3_bucket.models.arn,
          "${data.aws_s3_bucket.models.arn}/*"
        ]
      }
    ]
  })
}

# ---------------------------------------------------------------
# GitHub Actions Role — Frontend
# Scoped to the deploy_branch of the frontend repo
# ---------------------------------------------------------------

resource "aws_iam_role" "github_frontend" {
  name = "GitHubActions-Frontend-${var.environment}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Federated = data.aws_iam_openid_connect_provider.github.arn
      }
      Action = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
        }
        StringLike = {
          "token.actions.githubusercontent.com:sub" = "repo:${var.github_org}/${var.frontend_repo}:ref:refs/heads/${var.deploy_branch}"
        }
      }
    }]
  })

  tags = { Name = "GitHubActions-Frontend-${var.environment}" }
}

resource "aws_iam_role_policy" "github_frontend" {
  name = "FrontendDeployPolicy"
  role = aws_iam_role.github_frontend.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = ["s3:PutObject", "s3:DeleteObject", "s3:ListBucket"]
        Resource = [
          aws_s3_bucket.frontend.arn,
          "${aws_s3_bucket.frontend.arn}/*"
        ]
      },
      {
        Effect   = "Allow"
        Action   = ["cloudfront:CreateInvalidation"]
        Resource = "arn:aws:cloudfront::${data.aws_iam_openid_connect_provider.github.id}:distribution/${aws_cloudfront_distribution.frontend.id}"
      }
    ]
  })
}
