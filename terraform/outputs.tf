# ---------------------------------------------------------------
# These values are needed after apply:
#   - ALB DNS → add CNAME record for backend_domain
#   - CloudFront domain → add CNAME record for frontend_domain
#   - EC2 instance ID → add to GitHub Actions secrets
#   - GitHub Actions role ARNs → add to GitHub Actions secrets
#   - ACM DNS validation records → add to DNS provider before apply
# ---------------------------------------------------------------

output "alb_dns" {
  description = "ALB DNS name — add a CNAME record: api-v2.example.com → this value"
  value       = aws_lb.main.dns_name
}

output "cloudfront_domain" {
  description = "CloudFront domain — add a CNAME record: demo-v2.example.com → this value"
  value       = aws_cloudfront_distribution.frontend.domain_name
}

output "ec2_instance_id" {
  description = "EC2 instance ID — add to GitHub Actions secrets as EC2_INSTANCE_ID"
  value       = aws_instance.nemo_decoder.id
}

output "s3_frontend_bucket" {
  description = "Frontend S3 bucket name — add to GitHub Actions vars as S3_BUCKET_NAME"
  value       = aws_s3_bucket.frontend.bucket
}

output "cloudfront_distribution_id" {
  description = "CloudFront distribution ID — add to GitHub Actions vars as CLOUDFRONT_DISTRIBUTION_ID"
  value       = aws_cloudfront_distribution.frontend.id
}

output "github_backend_role_arn" {
  description = "IAM role ARN for backend GitHub Actions workflow"
  value       = aws_iam_role.github_backend.arn
}

output "github_frontend_role_arn" {
  description = "IAM role ARN for frontend GitHub Actions workflow"
  value       = aws_iam_role.github_frontend.arn
}

output "backend_cert_dns_validation" {
  description = "CNAME records to add to your DNS provider to validate the backend ACM certificate"
  value = {
    for dvo in aws_acm_certificate.backend.domain_validation_options : dvo.domain_name => {
      name  = dvo.resource_record_name
      type  = dvo.resource_record_type
      value = dvo.resource_record_value
    }
  }
}

output "frontend_cert_dns_validation" {
  description = "CNAME records to add to your DNS provider to validate the frontend ACM certificate"
  value = {
    for dvo in aws_acm_certificate.frontend.domain_validation_options : dvo.domain_name => {
      name  = dvo.resource_record_name
      type  = dvo.resource_record_type
      value = dvo.resource_record_value
    }
  }
}
