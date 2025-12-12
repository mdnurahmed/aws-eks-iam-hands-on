# Scenario 3: CI/CD Pipeline Admin Access to EKS
# This scenario demonstrates configuring IAM roles for CI/CD pipelines with admin access to EKS

terraform {
  required_version = ">= 1.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

# Data source for existing EKS cluster
data "aws_eks_cluster" "cluster" {
  name = var.cluster_name
}

# Data source for current AWS account
data "aws_caller_identity" "current" {}

# ============================================
# GitHub Actions OIDC Provider
# ============================================

# OIDC provider for GitHub Actions
resource "aws_iam_openid_connect_provider" "github_actions" {
  count = var.enable_github_actions ? 1 : 0

  url = "https://token.actions.githubusercontent.com"

  client_id_list = [
    "sts.amazonaws.com"
  ]

  # Thumbprint for GitHub's OIDC provider
  thumbprint_list = [
    "6938fd4d98bab03faadb97b34396831e3780aea1",
    "1c58a3a8518e8759bf075b76b750d4f2df264fcd"
  ]

  tags = var.tags
}

# IAM Role for GitHub Actions
resource "aws_iam_role" "github_actions_eks" {
  count = var.enable_github_actions ? 1 : 0

  name = "${var.cluster_name}-github-actions-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Federated = aws_iam_openid_connect_provider.github_actions[0].arn
      }
      Action = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
        }
        StringLike = {
          "token.actions.githubusercontent.com:sub" = var.github_repositories
        }
      }
    }]
  })

  tags = var.tags
}

# ============================================
# GitLab CI OIDC Provider
# ============================================

# OIDC provider for GitLab CI
resource "aws_iam_openid_connect_provider" "gitlab_ci" {
  count = var.enable_gitlab_ci ? 1 : 0

  url = var.gitlab_url

  client_id_list = [
    var.gitlab_url
  ]

  thumbprint_list = var.gitlab_thumbprints

  tags = var.tags
}

# IAM Role for GitLab CI
resource "aws_iam_role" "gitlab_ci_eks" {
  count = var.enable_gitlab_ci ? 1 : 0

  name = "${var.cluster_name}-gitlab-ci-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Federated = aws_iam_openid_connect_provider.gitlab_ci[0].arn
      }
      Action = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "${replace(var.gitlab_url, "https://", "")}:aud" = var.gitlab_url
        }
        StringLike = {
          "${replace(var.gitlab_url, "https://", "")}:sub" = var.gitlab_projects
        }
      }
    }]
  })

  tags = var.tags
}

# ============================================
# Traditional IAM Role for Jenkins/Other CI
# ============================================

# IAM Role for traditional CI/CD systems (Jenkins, CircleCI, etc.)
resource "aws_iam_role" "traditional_ci_eks" {
  count = var.enable_traditional_ci ? 1 : 0

  name = "${var.cluster_name}-ci-pipeline-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        AWS = var.ci_principal_arns
      }
      Action = "sts:AssumeRole"
      Condition = {
        StringEquals = {
          "sts:ExternalId" = var.ci_external_id
        }
        IpAddress = {
          "aws:SourceIp" = var.ci_allowed_ips
        }
      }
    }]
  })

  max_session_duration = var.ci_session_duration

  tags = var.tags
}

# ============================================
# Common IAM Policy for EKS Access
# ============================================

# IAM Policy for EKS cluster management
resource "aws_iam_policy" "eks_ci_policy" {
  name        = "${var.cluster_name}-ci-eks-policy"
  description = "Policy for CI/CD pipelines to manage EKS cluster"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "EKSClusterAccess"
        Effect = "Allow"
        Action = [
          "eks:DescribeCluster",
          "eks:ListClusters",
          "eks:DescribeNodegroup",
          "eks:ListNodegroups",
          "eks:DescribeUpdate",
          "eks:ListUpdates"
        ]
        Resource = "*"
      },
      {
        Sid    = "ECRAccess"
        Effect = "Allow"
        Action = [
          "ecr:GetAuthorizationToken",
          "ecr:BatchCheckLayerAvailability",
          "ecr:GetDownloadUrlForLayer",
          "ecr:BatchGetImage",
          "ecr:PutImage",
          "ecr:InitiateLayerUpload",
          "ecr:UploadLayerPart",
          "ecr:CompleteLayerUpload"
        ]
        Resource = "*"
      },
      {
        Sid    = "SecretsManagerAccess"
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue",
          "secretsmanager:DescribeSecret"
        ]
        Resource = "arn:aws:secretsmanager:${var.aws_region}:${data.aws_caller_identity.current.account_id}:secret:${var.cluster_name}/*"
      }
    ]
  })

  tags = var.tags
}

# Attach policy to GitHub Actions role
resource "aws_iam_role_policy_attachment" "github_actions_eks" {
  count = var.enable_github_actions ? 1 : 0

  role       = aws_iam_role.github_actions_eks[0].name
  policy_arn = aws_iam_policy.eks_ci_policy.arn
}

# Attach policy to GitLab CI role
resource "aws_iam_role_policy_attachment" "gitlab_ci_eks" {
  count = var.enable_gitlab_ci ? 1 : 0

  role       = aws_iam_role.gitlab_ci_eks[0].name
  policy_arn = aws_iam_policy.eks_ci_policy.arn
}

# Attach policy to traditional CI role
resource "aws_iam_role_policy_attachment" "traditional_ci_eks" {
  count = var.enable_traditional_ci ? 1 : 0

  role       = aws_iam_role.traditional_ci_eks[0].name
  policy_arn = aws_iam_policy.eks_ci_policy.arn
}

# ============================================
# EKS Access Entries for CI/CD Roles
# ============================================

# Access entry for GitHub Actions
resource "aws_eks_access_entry" "github_actions" {
  count = var.enable_github_actions ? 1 : 0

  cluster_name  = var.cluster_name
  principal_arn = aws_iam_role.github_actions_eks[0].arn
  type          = "STANDARD"

  tags = var.tags
}

# Associate admin policy for GitHub Actions
resource "aws_eks_access_policy_association" "github_actions_admin" {
  count = var.enable_github_actions ? 1 : 0

  cluster_name  = var.cluster_name
  principal_arn = aws_iam_role.github_actions_eks[0].arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"

  access_scope {
    type       = var.ci_access_scope_type
    namespaces = var.ci_access_scope_type == "namespace" ? var.ci_allowed_namespaces : []
  }

  depends_on = [
    aws_eks_access_entry.github_actions
  ]
}

# Access entry for GitLab CI
resource "aws_eks_access_entry" "gitlab_ci" {
  count = var.enable_gitlab_ci ? 1 : 0

  cluster_name  = var.cluster_name
  principal_arn = aws_iam_role.gitlab_ci_eks[0].arn
  type          = "STANDARD"

  tags = var.tags
}

# Associate admin policy for GitLab CI
resource "aws_eks_access_policy_association" "gitlab_ci_admin" {
  count = var.enable_gitlab_ci ? 1 : 0

  cluster_name  = var.cluster_name
  principal_arn = aws_iam_role.gitlab_ci_eks[0].arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"

  access_scope {
    type       = var.ci_access_scope_type
    namespaces = var.ci_access_scope_type == "namespace" ? var.ci_allowed_namespaces : []
  }

  depends_on = [
    aws_eks_access_entry.gitlab_ci
  ]
}

# Access entry for traditional CI
resource "aws_eks_access_entry" "traditional_ci" {
  count = var.enable_traditional_ci ? 1 : 0

  cluster_name  = var.cluster_name
  principal_arn = aws_iam_role.traditional_ci_eks[0].arn
  type          = "STANDARD"

  tags = var.tags
}

# Associate admin policy for traditional CI
resource "aws_eks_access_policy_association" "traditional_ci_admin" {
  count = var.enable_traditional_ci ? 1 : 0

  cluster_name  = var.cluster_name
  principal_arn = aws_iam_role.traditional_ci_eks[0].arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"

  access_scope {
    type       = var.ci_access_scope_type
    namespaces = var.ci_access_scope_type == "namespace" ? var.ci_allowed_namespaces : []
  }

  depends_on = [
    aws_eks_access_entry.traditional_ci
  ]
}
