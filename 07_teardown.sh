#!/bin/bash
# v0.1 Teardown Script
# Deletes all v0.1 infrastructure in the correct dependency order.
# IMPORTANT: Only run this after v0.2 production is confirmed stable
#            and DNS has been switched to v0.2 endpoints.
#
# Run: source 00_vars.sh && bash 07_teardown.sh

set -e

echo "=== WARNING: This will permanently delete all v0.1 infrastructure ==="
echo "Have you:"
echo "  1. Confirmed v0.2 production is stable?"
echo "  2. Switched DNS to v0.2 endpoints?"
echo ""
read -p "Type 'yes' to continue: " CONFIRM
if [ "$CONFIRM" != "yes" ]; then
  echo "Aborted."
  exit 1
fi

echo "=== Terminating EC2 Instance ==="
aws ec2 terminate-instances \
  --instance-ids $INSTANCE_ID \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

echo "Waiting for instance to terminate..."
aws ec2 wait instance-terminated \
  --instance-ids $INSTANCE_ID \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

echo "=== Deleting ALB Listeners and Load Balancer ==="
# Listeners are deleted automatically with the ALB
aws elbv2 delete-load-balancer \
  --load-balancer-arn $ALB_ARN \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

echo "Waiting for ALB to be deleted..."
sleep 30

echo "=== Deleting Target Groups ==="
aws elbv2 delete-target-group \
  --target-group-arn $TG_WEBSOCKET_ARN \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

aws elbv2 delete-target-group \
  --target-group-arn $TG_HEALTH_ARN \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

echo "=== Deleting NAT Gateway ==="
aws ec2 delete-nat-gateway \
  --nat-gateway-id $NAT_GW_ID \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

echo "Waiting for NAT Gateway to be deleted (takes ~60s)..."
aws ec2 wait nat-gateway-deleted \
  --nat-gateway-ids $NAT_GW_ID \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

echo "=== Releasing Elastic IP ==="
aws ec2 release-address \
  --allocation-id $NAT_EIP_ALLOC_ID \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

echo "=== Deleting Security Groups ==="
aws ec2 delete-security-group \
  --group-id $SG_EC2 \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

aws ec2 delete-security-group \
  --group-id $SG_ALB \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

echo "=== Deleting Subnets ==="
aws ec2 delete-subnet --subnet-id $SUBNET_PRIVATE_1A --profile $AWS_PROFILE --region $AWS_REGION
aws ec2 delete-subnet --subnet-id $SUBNET_PUBLIC_1A --profile $AWS_PROFILE --region $AWS_REGION
aws ec2 delete-subnet --subnet-id $SUBNET_PUBLIC_1B --profile $AWS_PROFILE --region $AWS_REGION

echo "=== Detaching and Deleting Internet Gateway ==="
aws ec2 detach-internet-gateway \
  --internet-gateway-id $IGW_ID \
  --vpc-id $VPC_ID \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

aws ec2 delete-internet-gateway \
  --internet-gateway-id $IGW_ID \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

echo "=== Deleting Route Tables ==="
# Fetch and delete non-main route tables
RTB_IDS=$(aws ec2 describe-route-tables \
  --filters "Name=vpc-id,Values=$VPC_ID" "Name=association.main,Values=false" \
  --query 'RouteTables[*].RouteTableId' \
  --output text \
  --profile $AWS_PROFILE \
  --region $AWS_REGION)

for RTB_ID in $RTB_IDS; do
  aws ec2 delete-route-table \
    --route-table-id $RTB_ID \
    --profile $AWS_PROFILE \
    --region $AWS_REGION
done

echo "=== Deleting VPC ==="
aws ec2 delete-vpc \
  --vpc-id $VPC_ID \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

echo "=== Disabling and Deleting CloudFront Distribution ==="
echo "Fetching current ETag..."
CF_ETAG=$(aws cloudfront get-distribution \
  --id $CF_FRONTEND_ID \
  --profile $AWS_PROFILE \
  --query 'ETag' \
  --output text)

# Must disable before deleting
aws cloudfront update-distribution \
  --id $CF_FRONTEND_ID \
  --if-match $CF_ETAG \
  --distribution-config "$(aws cloudfront get-distribution-config \
    --id $CF_FRONTEND_ID \
    --profile $AWS_PROFILE \
    --query 'DistributionConfig' \
    --output json | jq '.Enabled = false')" \
  --profile $AWS_PROFILE

echo "Waiting for CloudFront to disable (~10-15 min)..."
aws cloudfront wait distribution-deployed \
  --id $CF_FRONTEND_ID \
  --profile $AWS_PROFILE

CF_ETAG=$(aws cloudfront get-distribution \
  --id $CF_FRONTEND_ID \
  --profile $AWS_PROFILE \
  --query 'ETag' \
  --output text)

aws cloudfront delete-distribution \
  --id $CF_FRONTEND_ID \
  --if-match $CF_ETAG \
  --profile $AWS_PROFILE

echo "=== Emptying and Deleting Frontend S3 Bucket ==="
aws s3 rm s3://$S3_FRONTEND --recursive --profile $AWS_PROFILE
aws s3api delete-bucket --bucket $S3_FRONTEND --profile $AWS_PROFILE

echo "=== Deleting IAM Roles ==="
aws iam remove-role-from-instance-profile \
  --instance-profile-name nemo-decoder-ec2-profile \
  --role-name nemo-decoder-ec2-role \
  --profile $AWS_PROFILE

aws iam delete-instance-profile \
  --instance-profile-name nemo-decoder-ec2-profile \
  --profile $AWS_PROFILE

aws iam detach-role-policy \
  --role-name nemo-decoder-ec2-role \
  --policy-arn arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore \
  --profile $AWS_PROFILE

aws iam delete-role-policy \
  --role-name nemo-decoder-ec2-role \
  --policy-name S3ModelAccess \
  --profile $AWS_PROFILE

aws iam delete-role --role-name nemo-decoder-ec2-role --profile $AWS_PROFILE

aws iam delete-role-policy \
  --role-name GitHubActions-SpeechRecognitionBackend \
  --policy-name BackendDeployPolicy \
  --profile $AWS_PROFILE

aws iam delete-role --role-name GitHubActions-SpeechRecognitionBackend --profile $AWS_PROFILE

aws iam delete-role-policy \
  --role-name GitHubActions-SpeechRecognitionFrontend \
  --policy-name FrontendDeployPolicy \
  --profile $AWS_PROFILE

aws iam delete-role --role-name GitHubActions-SpeechRecognitionFrontend --profile $AWS_PROFILE

echo ""
echo "=== v0.1 Teardown Complete ==="
