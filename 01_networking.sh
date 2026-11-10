#!/bin/bash
# v0.1 Networking Setup
# Creates VPC, subnets, internet gateway, NAT gateway, and route tables
# Run: source 00_vars.sh && bash 01_networking.sh

set -e

echo "=== Creating VPC ==="
VPC_ID=$(aws ec2 create-vpc \
  --cidr-block $VPC_CIDR \
  --profile $AWS_PROFILE \
  --region $AWS_REGION \
  --query 'Vpc.VpcId' \
  --output text)

aws ec2 modify-vpc-attribute \
  --vpc-id $VPC_ID \
  --enable-dns-hostnames \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

aws ec2 create-tags \
  --resources $VPC_ID \
  --tags Key=Name,Value=nemo-vpc \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

echo "VPC_ID=$VPC_ID"

echo "=== Creating Public Subnets ==="
SUBNET_PUBLIC_1A=$(aws ec2 create-subnet \
  --vpc-id $VPC_ID \
  --cidr-block 10.0.1.0/24 \
  --availability-zone ${AWS_REGION}a \
  --profile $AWS_PROFILE \
  --region $AWS_REGION \
  --query 'Subnet.SubnetId' \
  --output text)

aws ec2 create-tags \
  --resources $SUBNET_PUBLIC_1A \
  --tags Key=Name,Value=nemo-public-1a \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

SUBNET_PUBLIC_1B=$(aws ec2 create-subnet \
  --vpc-id $VPC_ID \
  --cidr-block 10.0.2.0/24 \
  --availability-zone ${AWS_REGION}b \
  --profile $AWS_PROFILE \
  --region $AWS_REGION \
  --query 'Subnet.SubnetId' \
  --output text)

aws ec2 create-tags \
  --resources $SUBNET_PUBLIC_1B \
  --tags Key=Name,Value=nemo-public-1b \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

echo "SUBNET_PUBLIC_1A=$SUBNET_PUBLIC_1A"
echo "SUBNET_PUBLIC_1B=$SUBNET_PUBLIC_1B"

echo "=== Creating Private Subnet ==="
SUBNET_PRIVATE_1A=$(aws ec2 create-subnet \
  --vpc-id $VPC_ID \
  --cidr-block 10.0.10.0/24 \
  --availability-zone ${AWS_REGION}a \
  --profile $AWS_PROFILE \
  --region $AWS_REGION \
  --query 'Subnet.SubnetId' \
  --output text)

aws ec2 create-tags \
  --resources $SUBNET_PRIVATE_1A \
  --tags Key=Name,Value=nemo-private-1a \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

echo "SUBNET_PRIVATE_1A=$SUBNET_PRIVATE_1A"

echo "=== Creating Internet Gateway ==="
IGW_ID=$(aws ec2 create-internet-gateway \
  --profile $AWS_PROFILE \
  --region $AWS_REGION \
  --query 'InternetGateway.InternetGatewayId' \
  --output text)

aws ec2 attach-internet-gateway \
  --internet-gateway-id $IGW_ID \
  --vpc-id $VPC_ID \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

aws ec2 create-tags \
  --resources $IGW_ID \
  --tags Key=Name,Value=nemo-igw \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

echo "IGW_ID=$IGW_ID"

echo "=== Allocating Elastic IP for NAT Gateway ==="
NAT_EIP_ALLOC_ID=$(aws ec2 allocate-address \
  --domain vpc \
  --profile $AWS_PROFILE \
  --region $AWS_REGION \
  --query 'AllocationId' \
  --output text)

echo "NAT_EIP_ALLOC_ID=$NAT_EIP_ALLOC_ID"

echo "=== Creating NAT Gateway (in public subnet) ==="
NAT_GW_ID=$(aws ec2 create-nat-gateway \
  --subnet-id $SUBNET_PUBLIC_1A \
  --allocation-id $NAT_EIP_ALLOC_ID \
  --profile $AWS_PROFILE \
  --region $AWS_REGION \
  --query 'NatGateway.NatGatewayId' \
  --output text)

echo "Waiting for NAT Gateway to become available..."
aws ec2 wait nat-gateway-available \
  --nat-gateway-ids $NAT_GW_ID \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

echo "NAT_GW_ID=$NAT_GW_ID"

echo "=== Creating Public Route Table ==="
PUBLIC_RTB=$(aws ec2 create-route-table \
  --vpc-id $VPC_ID \
  --profile $AWS_PROFILE \
  --region $AWS_REGION \
  --query 'RouteTable.RouteTableId' \
  --output text)

aws ec2 create-route \
  --route-table-id $PUBLIC_RTB \
  --destination-cidr-block 0.0.0.0/0 \
  --gateway-id $IGW_ID \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

aws ec2 associate-route-table \
  --route-table-id $PUBLIC_RTB \
  --subnet-id $SUBNET_PUBLIC_1A \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

aws ec2 associate-route-table \
  --route-table-id $PUBLIC_RTB \
  --subnet-id $SUBNET_PUBLIC_1B \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

aws ec2 create-tags \
  --resources $PUBLIC_RTB \
  --tags Key=Name,Value=nemo-public-rtb \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

echo "=== Creating Private Route Table ==="
PRIVATE_RTB=$(aws ec2 create-route-table \
  --vpc-id $VPC_ID \
  --profile $AWS_PROFILE \
  --region $AWS_REGION \
  --query 'RouteTable.RouteTableId' \
  --output text)

aws ec2 create-route \
  --route-table-id $PRIVATE_RTB \
  --destination-cidr-block 0.0.0.0/0 \
  --nat-gateway-id $NAT_GW_ID \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

aws ec2 associate-route-table \
  --route-table-id $PRIVATE_RTB \
  --subnet-id $SUBNET_PRIVATE_1A \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

aws ec2 create-tags \
  --resources $PRIVATE_RTB \
  --tags Key=Name,Value=nemo-private-rtb \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

echo ""
echo "=== Networking Complete. Save these values to 00_vars.sh ==="
echo "VPC_ID=$VPC_ID"
echo "SUBNET_PUBLIC_1A=$SUBNET_PUBLIC_1A"
echo "SUBNET_PUBLIC_1B=$SUBNET_PUBLIC_1B"
echo "SUBNET_PRIVATE_1A=$SUBNET_PRIVATE_1A"
echo "IGW_ID=$IGW_ID"
echo "NAT_EIP_ALLOC_ID=$NAT_EIP_ALLOC_ID"
echo "NAT_GW_ID=$NAT_GW_ID"
