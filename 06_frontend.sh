#!/bin/bash
# v0.1 Frontend Setup
# Creates S3 bucket for static hosting and CloudFront distribution
# Run: source 00_vars.sh && bash 06_frontend.sh

set -e

echo "=== Creating S3 Frontend Bucket ==="
# Bucket name must be globally unique — append a random suffix
S3_FRONTEND="speech-recognition-frontend-$(openssl rand -hex 4)"

aws s3api create-bucket \
  --bucket $S3_FRONTEND \
  --region $AWS_REGION \
  --create-bucket-configuration LocationConstraint=$AWS_REGION \
  --profile $AWS_PROFILE

# Enable static website hosting
aws s3api put-bucket-website \
  --bucket $S3_FRONTEND \
  --website-configuration '{
    "IndexDocument": {"Suffix": "index.html"},
    "ErrorDocument": {"Key": "index.html"}
  }' \
  --profile $AWS_PROFILE

# Allow public read access
aws s3api put-public-access-block \
  --bucket $S3_FRONTEND \
  --public-access-block-configuration \
    BlockPublicAcls=false,IgnorePublicAcls=false,BlockPublicPolicy=false,RestrictPublicBuckets=false \
  --profile $AWS_PROFILE

aws s3api put-bucket-policy \
  --bucket $S3_FRONTEND \
  --policy "{
    \"Version\": \"2012-10-17\",
    \"Statement\": [
      {
        \"Sid\": \"PublicReadGetObject\",
        \"Effect\": \"Allow\",
        \"Principal\": \"*\",
        \"Action\": \"s3:GetObject\",
        \"Resource\": \"arn:aws:s3:::${S3_FRONTEND}/*\"
      }
    ]
  }" \
  --profile $AWS_PROFILE

echo "S3_FRONTEND=$S3_FRONTEND"
echo "S3 website URL: http://${S3_FRONTEND}.s3-website.${AWS_REGION}.amazonaws.com"

echo "=== Creating CloudFront Distribution ==="
# Note: ACM certificate for CloudFront must be in us-east-1
CF_DIST=$(aws cloudfront create-distribution \
  --distribution-config "{
    \"CallerReference\": \"nemo-frontend-$(date +%s)\",
    \"Comment\": \"Speech recognition frontend\",
    \"DefaultRootObject\": \"index.html\",
    \"Origins\": {
      \"Quantity\": 1,
      \"Items\": [
        {
          \"Id\": \"S3Origin\",
          \"DomainName\": \"${S3_FRONTEND}.s3-website.${AWS_REGION}.amazonaws.com\",
          \"CustomOriginConfig\": {
            \"HTTPPort\": 80,
            \"HTTPSPort\": 443,
            \"OriginProtocolPolicy\": \"http-only\"
          }
        }
      ]
    },
    \"DefaultCacheBehavior\": {
      \"TargetOriginId\": \"S3Origin\",
      \"ViewerProtocolPolicy\": \"redirect-to-https\",
      \"CachePolicyId\": \"658327ea-f89d-4fab-a63d-7e88639e58f6\",
      \"Compress\": true,
      \"AllowedMethods\": {
        \"Quantity\": 2,
        \"Items\": [\"GET\", \"HEAD\"]
      }
    },
    \"CustomErrorResponses\": {
      \"Quantity\": 1,
      \"Items\": [
        {
          \"ErrorCode\": 404,
          \"ResponsePagePath\": \"/index.html\",
          \"ResponseCode\": \"200\",
          \"ErrorCachingMinTTL\": 0
        }
      ]
    },
    \"PriceClass\": \"PriceClass_100\",
    \"Enabled\": true,
    \"HttpVersion\": \"http2\"
  }" \
  --profile $AWS_PROFILE \
  --query 'Distribution.{Id:Id,Domain:DomainName}')

CF_FRONTEND_ID=$(echo $CF_DIST | jq -r '.Id')
CF_FRONTEND_DOMAIN=$(echo $CF_DIST | jq -r '.Domain')

echo ""
echo "=== Frontend Complete. Save these values to 00_vars.sh ==="
echo "S3_FRONTEND=$S3_FRONTEND"
echo "CF_FRONTEND_ID=$CF_FRONTEND_ID"
echo "CF_FRONTEND_DOMAIN=$CF_FRONTEND_DOMAIN"
echo ""
echo "Note: CloudFront deployment takes ~10-15 minutes to propagate globally."
