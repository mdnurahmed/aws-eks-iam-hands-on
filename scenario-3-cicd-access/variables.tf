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

# ============================================
# GitHub Actions Configuration
# ============================================

variable "enable_github_actions" {
  description = "Enable GitHub Actions OIDC integration"
  type        = bool
  default     = true
}

variable "github_repositories" {
  description = "List of GitHub repositories allowed to assume the role (format: repo:org/repo:*)"
  type        = list(string)
  default = [
    "repo:your-org/your-repo:*"
  ]
}

# ============================================
# GitLab CI Configuration
# ============================================

variable "enable_gitlab_ci" {
  description = "Enable GitLab CI OIDC integration"
  type        = bool
  default     = false
}

variable "gitlab_url" {
  description = "GitLab instance URL"
  type        = string
  default     = "https://gitlab.com"
}

variable "gitlab_thumbprints" {
  description = "SSL certificate thumbprints for GitLab instance"
  type        = list(string)
  default = [
    "146a9b8f71b0e3e5f2f5e5f5e5f5e5f5e5f5e5f5"  # Replace with actual thumbprint
  ]
}

variable "gitlab_projects" {
  description = "List of GitLab projects allowed to assume the role (format: project_path:group/project:ref_type:branch:ref:main)"
  type        = list(string)
  default = [
    "project_path:your-group/your-project:*"
  ]
}

# ============================================
# Traditional CI/CD Configuration
# ============================================

variable "enable_traditional_ci" {
  description = "Enable traditional CI/CD integration (Jenkins, CircleCI, etc.)"
  type        = bool
  default     = false
}

variable "ci_principal_arns" {
  description = "List of AWS principal ARNs that can assume the CI/CD role"
  type        = list(string)
  default = [
    # Add your CI/CD IAM user or role ARNs here
    # Example: "arn:aws:iam::123456789012:user/jenkins"
  ]
}

variable "ci_external_id" {
  description = "External ID for CI/CD role assumption"
  type        = string
  default     = "eks-ci-external-id"
}

variable "ci_allowed_ips" {
  description = "List of IP addresses allowed to assume the CI/CD role"
  type        = list(string)
  default = [
    "0.0.0.0/0"  # Replace with your CI/CD system's IP range
  ]
}

variable "ci_session_duration" {
  description = "Maximum session duration for CI/CD role (in seconds)"
  type        = number
  default     = 3600  # 1 hour
}

# ============================================
# Access Scope Configuration
# ============================================

variable "ci_access_scope_type" {
  description = "Access scope type for CI/CD: 'cluster' for full access or 'namespace' for limited scope"
  type        = string
  default     = "cluster"

  validation {
    condition     = contains(["cluster", "namespace"], var.ci_access_scope_type)
    error_message = "Access scope type must be either 'cluster' or 'namespace'."
  }
}

variable "ci_allowed_namespaces" {
  description = "List of namespaces CI/CD can access (only used when ci_access_scope_type is 'namespace')"
  type        = list(string)
  default     = ["default", "production", "staging"]
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default = {
    Environment = "production"
    Project     = "eks-iam-demo"
    ManagedBy   = "terraform"
    Scenario    = "cicd-access"
  }
}
