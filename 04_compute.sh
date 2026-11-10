#!/bin/bash
# v0.1 EC2 Instance Setup
# Launches the GPU instance in the private subnet with the EC2 instance role
# Run: source 00_vars.sh && bash 04_compute.sh
#
# AMI: Find the latest Deep Learning AMI (Ubuntu) for your region:
#   aws ec2 describe-images \
#     --owners amazon \
#     --filters "Name=name,Values=Deep Learning AMI GPU PyTorch*Ubuntu*" \
#     --query 'sort_by(Images, &CreationDate)[-1].ImageId' \
#     --output text \
#     --region ca-central-1 --profile infra-reader

set -e

echo "=== Launching EC2 Instance ==="
INSTANCE_ID=$(aws ec2 run-instances \
  --image-id $AMI_ID \
  --instance-type $INSTANCE_TYPE \
  --subnet-id $SUBNET_PRIVATE_1A \
  --security-group-ids $SG_EC2 \
  --iam-instance-profile Name=nemo-decoder-ec2-profile \
  --key-name $KEY_PAIR_NAME \
  --block-device-mappings '[{"DeviceName":"/dev/sda1","Ebs":{"VolumeSize":100,"VolumeType":"gp3"}}]' \
  --profile $AWS_PROFILE \
  --region $AWS_REGION \
  --query 'Instances[0].InstanceId' \
  --output text)

aws ec2 create-tags \
  --resources $INSTANCE_ID \
  --tags Key=Name,Value=nemo-decoder-universal \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

echo "Waiting for instance to be running..."
aws ec2 wait instance-running \
  --instance-ids $INSTANCE_ID \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

echo ""
echo "=== Compute Complete. Save these values to 00_vars.sh ==="
echo "INSTANCE_ID=$INSTANCE_ID"
