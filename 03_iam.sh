#!/bin/bash
# v0.1 IAM Setup
# Creates EC2 instance role and GitHub Actions OIDC roles
# Run: source 00_vars.sh && bash 03_iam.sh

set -e

echo "=== Creating EC2 Instance Role ==="
aws iam create-role \
  --role-name nemo-decoder-ec2-role \
  --assume-role-policy-document '{
    "Version": "2012-10-17",
    "Statement": [
      {
        "Effect": "Allow",
        "Principal": { "Service": "ec2.amazonaws.com" },
        "Action": "sts:AssumeRole"
      }
    ]
  }' \
  --profile $AWS_PROFILE

# SSM access for remote commands via GitHub Actions
aws iam attach-role-policy \
  --role-name nemo-decoder-ec2-role \
  --policy-arn arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore \
  --profile $AWS_PROFILE

# S3 read access for downloading models
aws iam put-role-policy \
  --role-name nemo-decoder-ec2-role \
  --policy-name S3ModelAccess \
  --policy-document "{
    \"Version\": \"2012-10-17\",
    \"Statement\": [
      {
        \"Effect\": \"Allow\",
        \"Action\": [\"s3:GetObject\", \"s3:ListBucket\"],
        \"Resource\": [
          \"arn:aws:s3:::${S3_MODELS}\",
          \"arn:aws:s3:::${S3_MODELS}/*\"
        ]
      }
    ]
  }" \
  --profile $AWS_PROFILE

aws iam create-instance-profile \
  --instance-profile-name nemo-decoder-ec2-profile \
  --profile $AWS_PROFILE

aws iam add-role-to-instance-profile \
  --instance-profile-name nemo-decoder-ec2-profile \
  --role-name nemo-decoder-ec2-role \
  --profile $AWS_PROFILE

echo "EC2 role created: nemo-decoder-ec2-role"

echo "=== Setting up GitHub Actions OIDC Provider ==="
aws iam create-open-id-connect-provider \
  --url https://token.actions.githubusercontent.com \
  --client-id-list sts.amazonaws.com \
  --thumbprint-list 6938fd4d98bab03faadb97b34396831e3780aea1 \
  --profile $AWS_PROFILE

echo "=== Creating GitHub Actions Role for Backend ==="
aws iam create-role \
  --role-name GitHubActions-SpeechRecognitionBackend \
  --assume-role-policy-document "{
    \"Version\": \"2012-10-17\",
    \"Statement\": [
      {
        \"Effect\": \"Allow\",
        \"Principal\": {
          \"Federated\": \"arn:aws:iam::${AWS_ACCOUNT_ID}:oidc-provider/token.actions.githubusercontent.com\"
        },
        \"Action\": \"sts:AssumeRoleWithWebIdentity\",
        \"Condition\": {
          \"StringEquals\": {
            \"token.actions.githubusercontent.com:aud\": \"sts.amazonaws.com\"
          },
          \"StringLike\": {
            \"token.actions.githubusercontent.com:sub\": \"repo:<GITHUB_ORG>/nemo-online-decoder-light:*\"
          }
        }
      }
    ]
  }" \
  --profile $AWS_PROFILE

aws iam put-role-policy \
  --role-name GitHubActions-SpeechRecognitionBackend \
  --policy-name BackendDeployPolicy \
  --policy-document "{
    \"Version\": \"2012-10-17\",
    \"Statement\": [
      {
        \"Effect\": \"Allow\",
        \"Action\": [
          \"ssm:SendCommand\",
          \"ssm:GetCommandInvocation\"
        ],
        \"Resource\": \"*\"
      },
      {
        \"Effect\": \"Allow\",
        \"Action\": [
          \"ec2:DescribeInstances\",
          \"ec2:DescribeInstanceStatus\"
        ],
        \"Resource\": \"*\"
      },
      {
        \"Effect\": \"Allow\",
        \"Action\": [
          \"elasticloadbalancing:DescribeTargetHealth\"
        ],
        \"Resource\": \"*\"
      },
      {
        \"Effect\": \"Allow\",
        \"Action\": [
          \"s3:GetObject\",
          \"s3:ListBucket\",
          \"s3:PutObject\"
        ],
        \"Resource\": [
          \"arn:aws:s3:::${S3_MODELS}\",
          \"arn:aws:s3:::${S3_MODELS}/*\"
        ]
      }
    ]
  }" \
  --profile $AWS_PROFILE

echo "Backend GitHub Actions role created"

echo "=== Creating GitHub Actions Role for Frontend ==="
aws iam create-role \
  --role-name GitHubActions-SpeechRecognitionFrontend \
  --assume-role-policy-document "{
    \"Version\": \"2012-10-17\",
    \"Statement\": [
      {
        \"Effect\": \"Allow\",
        \"Principal\": {
          \"Federated\": \"arn:aws:iam::${AWS_ACCOUNT_ID}:oidc-provider/token.actions.githubusercontent.com\"
        },
        \"Action\": \"sts:AssumeRoleWithWebIdentity\",
        \"Condition\": {
          \"StringEquals\": {
            \"token.actions.githubusercontent.com:aud\": \"sts.amazonaws.com\"
          },
          \"StringLike\": {
            \"token.actions.githubusercontent.com:sub\": \"repo:<GITHUB_ORG>/speech-recognition-frontend:*\"
          }
        }
      }
    ]
  }" \
  --profile $AWS_PROFILE

aws iam put-role-policy \
  --role-name GitHubActions-SpeechRecognitionFrontend \
  --policy-name FrontendDeployPolicy \
  --policy-document "{
    \"Version\": \"2012-10-17\",
    \"Statement\": [
      {
        \"Effect\": \"Allow\",
        \"Action\": [
          \"s3:PutObject\",
          \"s3:DeleteObject\",
          \"s3:ListBucket\"
        ],
        \"Resource\": [
          \"arn:aws:s3:::${S3_FRONTEND}\",
          \"arn:aws:s3:::${S3_FRONTEND}/*\"
        ]
      },
      {
        \"Effect\": \"Allow\",
        \"Action\": [
          \"cloudfront:CreateInvalidation\"
        ],
        \"Resource\": \"arn:aws:cloudfront::${AWS_ACCOUNT_ID}:distribution/${CF_FRONTEND_ID}\"
      }
    ]
  }" \
  --profile $AWS_PROFILE

echo "Frontend GitHub Actions role created"

echo ""
echo "=== IAM Complete ==="
