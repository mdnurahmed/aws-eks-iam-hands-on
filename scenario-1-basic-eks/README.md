# Scenario 1: Basic EKS Cluster with IAM Admin Access

## Overview
This scenario demonstrates how to create a basic EKS cluster with proper IAM configuration using the new EKS Access Entry API instead of the traditional aws-auth ConfigMap.

## What You'll Learn
- Creating an EKS cluster with Terraform
- Setting up IAM roles for the cluster and node groups
- Using the new EKS Access Entry API for cluster access
- Configuring cluster admin access using EKS Access Policies
- Understanding the difference between old (aws-auth ConfigMap) and new (Access Entries) approaches

## Architecture
```
┌─────────────────────────────────────────────────────────────┐
│                         AWS Account                          │
│                                                              │
│  ┌────────────────┐         ┌──────────────────────────┐   │
│  │  IAM Admin     │         │      EKS Cluster         │   │
│  │     Role       │────────▶│  - Control Plane         │   │
│  │                │  Access │  - OIDC Provider         │   │
│  └────────────────┘  Entry  │  - Access Entry API      │   │
│                              └──────────────────────────┘   │
│                                        │                     │
│                                        │                     │
│                              ┌──────────────────────────┐   │
│                              │     Node Group           │   │
│                              │  - t3.medium instances   │   │
│                              │  - Private Subnets       │   │
│                              └──────────────────────────┘   │
└─────────────────────────────────────────────────────────────┘
```

## Prerequisites
- AWS Account with appropriate permissions
- Terraform >= 1.0
- AWS CLI configured
- kubectl installed

## Usage

### 1. Initialize Terraform
```bash
terraform init
```

### 2. Review the Plan
```bash
terraform plan
```

### 3. Apply the Configuration
```bash
terraform apply
```

### 4. Configure kubectl
After the cluster is created, configure kubectl:
```bash
aws eks update-kubeconfig --region us-east-1 --name demo-eks-cluster
```

### 5. Verify Access
```bash
kubectl get nodes
kubectl get pods -A
```

### 6. Assume Admin Role (Optional)
If you want to test with the admin role:
```bash
# Get temporary credentials
aws sts assume-role \
  --role-arn $(terraform output -raw cluster_admin_role_arn) \
  --role-session-name eks-admin-session

# Export the credentials
export AWS_ACCESS_KEY_ID="..."
export AWS_SECRET_ACCESS_KEY="..."
export AWS_SESSION_TOKEN="..."

# Update kubeconfig with the assumed role
aws eks update-kubeconfig --region us-east-1 --name demo-eks-cluster
```

## Key Components

### IAM Roles
1. **Cluster Role**: Required by EKS to manage AWS resources
2. **Node Role**: Required by worker nodes to join the cluster and access ECR
3. **Admin Role**: Custom role for cluster administration

### EKS Access Entry (NEW)
```hcl
resource "aws_eks_access_entry" "cluster_admin" {
  cluster_name  = aws_eks_cluster.main.name
  principal_arn = aws_iam_role.cluster_admin.arn
  type          = "STANDARD"
}
```

### EKS Access Policy Association (NEW)
```hcl
resource "aws_eks_access_policy_association" "cluster_admin" {
  cluster_name  = aws_eks_cluster.main.name
  principal_arn = aws_iam_role.cluster_admin.arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"

  access_scope {
    type = "cluster"
  }
}
```

## Authentication Mode
The cluster uses `API_AND_CONFIG_MAP` mode, which supports both:
- The new Access Entry API (recommended)
- The legacy aws-auth ConfigMap (for backward compatibility)

## Cleanup
To destroy all resources:
```bash
terraform destroy
```

## Cost Estimation
- EKS Cluster: ~$73/month
- EC2 Instances (2x t3.medium): ~$60/month
- NAT Gateway: ~$32/month
- **Total**: ~$165/month

## Next Steps
- Proceed to Scenario 2 to learn about developer read-only access
- Explore Scenario 3 for CI/CD pipeline configuration
- Check Scenario 4 for IRSA implementation
