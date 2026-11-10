#!/bin/bash
# v0.1 Security Groups Setup
# Creates security groups for the ALB (public) and EC2 (private)
# Run: source 00_vars.sh && bash 02_security_groups.sh

set -e

echo "=== Creating ALB Security Group ==="
SG_ALB=$(aws ec2 create-security-group \
  --group-name nemo-alb-sg \
  --description "Security group for NeMo ALB" \
  --vpc-id $VPC_ID \
  --profile $AWS_PROFILE \
  --region $AWS_REGION \
  --query 'GroupId' \
  --output text)

# Allow inbound HTTP and HTTPS from anywhere
aws ec2 authorize-security-group-ingress \
  --group-id $SG_ALB \
  --protocol tcp \
  --port 80 \
  --cidr 0.0.0.0/0 \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

aws ec2 authorize-security-group-ingress \
  --group-id $SG_ALB \
  --protocol tcp \
  --port 443 \
  --cidr 0.0.0.0/0 \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

aws ec2 create-tags \
  --resources $SG_ALB \
  --tags Key=Name,Value=nemo-alb-sg \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

echo "SG_ALB=$SG_ALB"

echo "=== Creating EC2 Security Group ==="
SG_EC2=$(aws ec2 create-security-group \
  --group-name nemo-decoder-sg \
  --description "Security group for NeMo decoder EC2" \
  --vpc-id $VPC_ID \
  --profile $AWS_PROFILE \
  --region $AWS_REGION \
  --query 'GroupId' \
  --output text)

# Allow WebSocket traffic from ALB only
aws ec2 authorize-security-group-ingress \
  --group-id $SG_EC2 \
  --protocol tcp \
  --port 8765 \
  --source-group $SG_ALB \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

# Allow health check traffic from ALB only
aws ec2 authorize-security-group-ingress \
  --group-id $SG_EC2 \
  --protocol tcp \
  --port 8080 \
  --source-group $SG_ALB \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

aws ec2 create-tags \
  --resources $SG_EC2 \
  --tags Key=Name,Value=nemo-decoder-sg \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

echo "SG_EC2=$SG_EC2"

echo ""
echo "=== Security Groups Complete. Save these values to 00_vars.sh ==="
echo "SG_ALB=$SG_ALB"
echo "SG_EC2=$SG_EC2"
