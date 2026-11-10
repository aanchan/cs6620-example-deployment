terraform {
  required_version = ">= 1.6"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }

  backend "s3" {
    bucket  = "<YOUR_STATE_BUCKET>" # pre-existing S3 bucket for Terraform state
    key     = "v02/terraform.tfstate"
    region  = "ca-central-1"
    profile = "terraform-deployer"
  }
}

# Primary provider — ca-central-1
provider "aws" {
  region  = var.aws_region
  profile = var.aws_profile
}

# Secondary provider — us-east-1 for CloudFront ACM certificates
# CloudFront only accepts certificates issued in us-east-1
provider "aws" {
  alias   = "us_east_1"
  region  = "us-east-1"
  profile = var.aws_profile
}

# Reference the existing models S3 bucket rather than creating a new one
data "aws_s3_bucket" "models" {
  bucket = var.s3_models_bucket
}

# Reference the existing GitHub Actions OIDC provider created for v0.1
data "aws_iam_openid_connect_provider" "github" {
  url = "https://token.actions.githubusercontent.com"
}
