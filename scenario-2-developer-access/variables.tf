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

variable "developer_principal_arns" {
  description = "List of AWS principal ARNs that can assume the developer role"
  type        = list(string)
  default = [
    # Add your AWS account root or specific IAM users/roles here
    # Example: "arn:aws:iam::123456789012:root"
  ]
}

variable "external_id" {
  description = "External ID for assume role (adds extra security)"
  type        = string
  default     = "eks-developer-external-id"
}

variable "access_scope_type" {
  description = "Access scope type: 'cluster' for full cluster access or 'namespace' for specific namespaces"
  type        = string
  default     = "cluster"

  validation {
    condition     = contains(["cluster", "namespace"], var.access_scope_type)
    error_message = "Access scope type must be either 'cluster' or 'namespace'."
  }
}

variable "allowed_namespaces" {
  description = "List of namespaces the developer can access (only used when access_scope_type is 'namespace')"
  type        = list(string)
  default     = ["default", "development"]
}

variable "create_iam_user" {
  description = "Whether to create an IAM user for demonstration purposes"
  type        = bool
  default     = false
}

variable "create_access_key" {
  description = "Whether to create access keys for the IAM user (NOT recommended for production)"
  type        = bool
  default     = false
}

variable "direct_user_arns" {
  description = "List of IAM user ARNs to grant direct access (without assuming a role)"
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default = {
    Environment = "dev"
    Project     = "eks-iam-demo"
    ManagedBy   = "terraform"
    Scenario    = "developer-access"
  }
}
