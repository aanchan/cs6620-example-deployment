variable "aws_region" {
  description = "Primary AWS region"
  type        = string
  default     = "ca-central-1"
}

variable "aws_profile" {
  description = "AWS CLI profile to use"
  type        = string
  default     = "terraform-deployer"
}

variable "environment" {
  description = "Environment name — used in resource names and tags"
  type        = string
}

variable "deploy_branch" {
  description = "Git branch that is allowed to assume the GitHub Actions IAM roles"
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block for the new VPC"
  type        = string
  default     = "10.1.0.0/16"
}

variable "instance_type" {
  description = "EC2 instance type for the NeMo decoder"
  type        = string
  default     = "g4dn.xlarge"
}

variable "frontend_domain" {
  description = "Public domain for the frontend (e.g. demo-v2.example.com)"
  type        = string
}

variable "backend_domain" {
  description = "Public domain for the backend API (e.g. api-v2.example.com)"
  type        = string
}

variable "s3_models_bucket" {
  description = "Name of the existing S3 bucket containing NeMo models"
  type        = string
}

variable "github_org" {
  description = "GitHub organisation or username that owns both repos"
  type        = string
}

variable "backend_repo" {
  description = "GitHub repository name for the backend"
  type        = string
  default     = "nemo-online-decoder-light"
}

variable "frontend_repo" {
  description = "GitHub repository name for the frontend"
  type        = string
  default     = "speech-recognition-frontend"
}

variable "docker_image" {
  description = "Docker Hub image name for the NeMo decoder"
  type        = string
  default     = "<DOCKERHUB_USER>/nemo-decoder-light"
}
