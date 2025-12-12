# Scenario 2: Developer Read-Only Access with EKS Access Entries
# This scenario demonstrates granting read-only access to developers using the new Access Entry API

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

# IAM Role for Developer Access
resource "aws_iam_role" "developer" {
  name = "${var.cluster_name}-developer-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        AWS = var.developer_principal_arns
      }
      Condition = {
        StringEquals = {
          "sts:ExternalId" = var.external_id
        }
      }
    }]
  })

  tags = var.tags
}

# IAM Policy for EKS Describe Operations
resource "aws_iam_policy" "eks_describe_policy" {
  name        = "${var.cluster_name}-developer-describe-policy"
  description = "Policy for developers to describe EKS cluster resources"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "EKSDescribeCluster"
        Effect = "Allow"
        Action = [
          "eks:DescribeCluster",
          "eks:ListClusters"
        ]
        Resource = "*"
      },
      {
        Sid    = "EKSDescribeNodegroups"
        Effect = "Allow"
        Action = [
          "eks:DescribeNodegroup",
          "eks:ListNodegroups"
        ]
        Resource = "*"
      },
      {
        Sid    = "EKSListAddonsAndUpdates"
        Effect = "Allow"
        Action = [
          "eks:ListAddons",
          "eks:DescribeAddon",
          "eks:ListUpdates",
          "eks:DescribeUpdate"
        ]
        Resource = "*"
      }
    ]
  })

  tags = var.tags
}

# Attach policy to developer role
resource "aws_iam_role_policy_attachment" "developer_eks_describe" {
  role       = aws_iam_role.developer.name
  policy_arn = aws_iam_policy.eks_describe_policy.arn
}

# EKS Access Entry for Developer Role
resource "aws_eks_access_entry" "developer" {
  cluster_name  = var.cluster_name
  principal_arn = aws_iam_role.developer.arn
  type          = "STANDARD"

  tags = var.tags
}

# Associate View-Only Access Policy
# This grants read-only access to all Kubernetes resources
resource "aws_eks_access_policy_association" "developer_view" {
  cluster_name  = var.cluster_name
  principal_arn = aws_iam_role.developer.arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSViewPolicy"

  access_scope {
    type       = var.access_scope_type
    namespaces = var.access_scope_type == "namespace" ? var.allowed_namespaces : []
  }

  depends_on = [
    aws_eks_access_entry.developer
  ]
}

# Optional: IAM User for direct developer access (for demo purposes)
resource "aws_iam_user" "developer" {
  count = var.create_iam_user ? 1 : 0
  name  = "${var.cluster_name}-developer-user"
  path  = "/developers/"

  tags = var.tags
}

# IAM Policy allowing the user to assume the developer role
resource "aws_iam_user_policy" "developer_assume_role" {
  count = var.create_iam_user ? 1 : 0
  name  = "AssumeEKSDeveloperRole"
  user  = aws_iam_user.developer[0].name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = "sts:AssumeRole"
      Resource = aws_iam_role.developer.arn
    }]
  })
}

# Optional: Access key for the developer user (NOT recommended for production)
resource "aws_iam_access_key" "developer" {
  count = var.create_iam_user && var.create_access_key ? 1 : 0
  user  = aws_iam_user.developer[0].name
}

# Alternative: EKS Access Entry for individual IAM users
resource "aws_eks_access_entry" "developer_users" {
  for_each = toset(var.direct_user_arns)

  cluster_name  = var.cluster_name
  principal_arn = each.value
  type          = "STANDARD"

  tags = var.tags
}

# Associate View Policy for individual users
resource "aws_eks_access_policy_association" "developer_users_view" {
  for_each = toset(var.direct_user_arns)

  cluster_name  = var.cluster_name
  principal_arn = each.value
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSViewPolicy"

  access_scope {
    type       = var.access_scope_type
    namespaces = var.access_scope_type == "namespace" ? var.allowed_namespaces : []
  }

  depends_on = [
    aws_eks_access_entry.developer_users
  ]
}
