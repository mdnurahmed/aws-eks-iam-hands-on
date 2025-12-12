variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "cluster_name" {
  description = "Name of the existing EKS cluster"
  type        = string
  default     = "demo-eks-cluster"
}

variable "app_namespace" {
  description = "Kubernetes namespace for the application"
  type        = string
  default     = "irsa-demo"
}

variable "s3_service_account_name" {
  description = "Name of the Kubernetes service account for S3 access"
  type        = string
  default     = "s3-access-sa"
}

variable "dynamodb_service_account_name" {
  description = "Name of the Kubernetes service account for DynamoDB access"
  type        = string
  default     = "dynamodb-access-sa"
}

variable "secrets_service_account_name" {
  description = "Name of the Kubernetes service account for Secrets Manager access"
  type        = string
  default     = "secrets-access-sa"
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default = {
    Environment = "dev"
    Project     = "eks-iam-demo"
    ManagedBy   = "terraform"
    Scenario    = "irsa"
  }
}
