#!/bin/bash
# v0.1 Infrastructure Variables
# Fill in these values as resources are created.
# Source this file before running any other script:
#   source 00_vars.sh

export AWS_REGION="ca-central-1"
export AWS_ACCOUNT_ID="<YOUR_ACCOUNT_ID>"
export AWS_PROFILE="terraform-deployer"

# VPC
export VPC_ID="<VPC_ID>"
export VPC_CIDR="10.0.0.0/16"

# Subnets
export SUBNET_PUBLIC_1A="<SUBNET_PUBLIC_1A_ID>"
export SUBNET_PUBLIC_1B="<SUBNET_PUBLIC_1B_ID>"
export SUBNET_PRIVATE_1A="<SUBNET_PRIVATE_1A_ID>"

# Gateways
export IGW_ID="<INTERNET_GATEWAY_ID>"
export NAT_GW_ID="<NAT_GATEWAY_ID>"
export NAT_EIP_ALLOC_ID="<EIP_ALLOCATION_ID>"

# Security Groups
export SG_ALB="<ALB_SECURITY_GROUP_ID>"
export SG_EC2="<EC2_SECURITY_GROUP_ID>"

# EC2
export INSTANCE_ID="<EC2_INSTANCE_ID>"
export INSTANCE_TYPE="g4dn.xlarge"
export AMI_ID="<DEEP_LEARNING_AMI_ID>"
export KEY_PAIR_NAME="<YOUR_KEY_PAIR_NAME>"

# ALB
export ALB_ARN="<ALB_ARN>"
export ALB_DNS="<ALB_DNS_NAME>"

# Target Groups
export TG_WEBSOCKET_ARN="<WEBSOCKET_TARGET_GROUP_ARN>"
export TG_HEALTH_ARN="<HEALTH_TARGET_GROUP_ARN>"

# S3
export S3_MODELS="<MODEL_BUCKET_NAME>"
export S3_FRONTEND="<FRONTEND_BUCKET_NAME>"

# CloudFront
export CF_FRONTEND_ID="<CLOUDFRONT_DISTRIBUTION_ID>"
export CF_FRONTEND_DOMAIN="<CLOUDFRONT_DOMAIN>.cloudfront.net"

# IAM
export ROLE_EC2_INSTANCE="arn:aws:iam::${AWS_ACCOUNT_ID}:role/nemo-decoder-ec2-role"
export ROLE_GITHUB_BACKEND="arn:aws:iam::${AWS_ACCOUNT_ID}:role/GitHubActions-SpeechRecognitionBackend"
export ROLE_GITHUB_FRONTEND="arn:aws:iam::${AWS_ACCOUNT_ID}:role/GitHubActions-SpeechRecognitionFrontend"

# Docker
export DOCKER_IMAGE="<DOCKERHUB_USER>/nemo-decoder-light"
export CONTAINER_NAME="nemo-decoder"
