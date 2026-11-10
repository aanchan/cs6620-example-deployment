#!/bin/bash
# v0.1 Application Load Balancer Setup
# Creates ALB, target groups, and listeners
# Run: source 00_vars.sh && bash 05_load_balancer.sh

set -e

echo "=== Creating ALB ==="
ALB_ARN=$(aws elbv2 create-load-balancer \
  --name nemo-decoder-alb \
  --subnets $SUBNET_PUBLIC_1A $SUBNET_PUBLIC_1B \
  --security-groups $SG_ALB \
  --scheme internet-facing \
  --type application \
  --profile $AWS_PROFILE \
  --region $AWS_REGION \
  --query 'LoadBalancers[0].LoadBalancerArn' \
  --output text)

ALB_DNS=$(aws elbv2 describe-load-balancers \
  --load-balancer-arns $ALB_ARN \
  --profile $AWS_PROFILE \
  --region $AWS_REGION \
  --query 'LoadBalancers[0].DNSName' \
  --output text)

echo "ALB_ARN=$ALB_ARN"
echo "ALB_DNS=$ALB_DNS"

echo "=== Creating WebSocket Target Group (port 8765) ==="
TG_WEBSOCKET_ARN=$(aws elbv2 create-target-group \
  --name nemo-decoder-tg \
  --protocol HTTP \
  --port 8765 \
  --vpc-id $VPC_ID \
  --target-type instance \
  --health-check-protocol HTTP \
  --health-check-port 8080 \
  --health-check-path /health \
  --healthy-threshold-count 2 \
  --unhealthy-threshold-count 3 \
  --health-check-interval-seconds 30 \
  --profile $AWS_PROFILE \
  --region $AWS_REGION \
  --query 'TargetGroups[0].TargetGroupArn' \
  --output text)

# Register EC2 instance with target group
aws elbv2 register-targets \
  --target-group-arn $TG_WEBSOCKET_ARN \
  --targets Id=$INSTANCE_ID \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

echo "TG_WEBSOCKET_ARN=$TG_WEBSOCKET_ARN"

echo "=== Creating Health Target Group (port 8080) ==="
TG_HEALTH_ARN=$(aws elbv2 create-target-group \
  --name nemo-health-tg \
  --protocol HTTP \
  --port 8080 \
  --vpc-id $VPC_ID \
  --target-type instance \
  --health-check-protocol HTTP \
  --health-check-port 8080 \
  --health-check-path /health \
  --healthy-threshold-count 2 \
  --unhealthy-threshold-count 3 \
  --health-check-interval-seconds 30 \
  --profile $AWS_PROFILE \
  --region $AWS_REGION \
  --query 'TargetGroups[0].TargetGroupArn' \
  --output text)

aws elbv2 register-targets \
  --target-group-arn $TG_HEALTH_ARN \
  --targets Id=$INSTANCE_ID \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

echo "TG_HEALTH_ARN=$TG_HEALTH_ARN"

echo "=== Creating HTTPS Listener (port 443) ==="
# ACM certificate must exist in ca-central-1 before this step
# See: aws acm list-certificates --region ca-central-1 --profile infra-reader
aws elbv2 create-listener \
  --load-balancer-arn $ALB_ARN \
  --protocol HTTPS \
  --port 443 \
  --ssl-policy ELBSecurityPolicy-TLS13-1-2-2021-06 \
  --certificates CertificateArn=$ACM_CERT_ARN \
  --default-actions Type=forward,TargetGroupArn=$TG_WEBSOCKET_ARN \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

echo "=== Creating HTTP Listener (port 80 → redirect to HTTPS) ==="
aws elbv2 create-listener \
  --load-balancer-arn $ALB_ARN \
  --protocol HTTP \
  --port 80 \
  --default-actions \
    Type=redirect,RedirectConfig='{Protocol=HTTPS,Port=443,StatusCode=HTTP_301}' \
  --profile $AWS_PROFILE \
  --region $AWS_REGION

echo ""
echo "=== Load Balancer Complete. Save these values to 00_vars.sh ==="
echo "ALB_ARN=$ALB_ARN"
echo "ALB_DNS=$ALB_DNS"
echo "TG_WEBSOCKET_ARN=$TG_WEBSOCKET_ARN"
echo "TG_HEALTH_ARN=$TG_HEALTH_ARN"
