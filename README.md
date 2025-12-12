# Mastering AWS IAM for EKS: Complete Hands-On Guide

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![Terraform](https://img.shields.io/badge/Terraform-1.0+-purple.svg)](https://www.terraform.io/)
[![AWS](https://img.shields.io/badge/AWS-EKS-orange.svg)](https://aws.amazon.com/eks/)

Complete hands-on examples demonstrating different ways to manage AWS IAM for EKS cluster access. This repository accompanies the blog post on dev.to covering IAM authentication, authorization, and the new EKS Access Entries API.

## 📚 Blog Post

Read the full article: [Different Ways to Manage AWS IAM to Connect to an EKS Cluster](https://dev.to/YOUR_USERNAME/eks-iam-guide)

## 🎯 What You'll Learn

- How IAM authentication and authorization works with Amazon EKS
- The difference between **old** (aws-auth ConfigMap) and **new** (Access Entries) approaches
- Setting up EKS Access Policies for fine-grained permissions
- Configuring OIDC provider for IAM Roles for Service Accounts (IRSA)
- Implementing secure CI/CD access to EKS clusters
- Best practices for production-grade IAM configuration

## 🗂️ Repository Structure

```
.
├── scenario-1-basic-eks/          # Create EKS cluster with IAM setup
├── scenario-2-developer-access/   # Read-only access with Access Entries
├── scenario-3-cicd-access/        # CI/CD pipeline integration (GitHub, GitLab, Jenkins)
├── scenario-4-irsa/               # IAM Roles for Service Accounts
└── lambda-app/                    # Sample app demonstrating IRSA
```

## 🚀 Quick Start

### Prerequisites

- AWS Account with appropriate permissions
- AWS CLI configured (`aws configure`)
- Terraform >= 1.0
- kubectl installed
- Basic understanding of Kubernetes and AWS

### Getting Started

1. **Clone the repository**
   ```bash
   git clone https://github.com/YOUR_USERNAME/eks-iam-hands-on.git
   cd eks-iam-hands-on
   ```

2. **Start with Scenario 1** (Basic EKS cluster)
   ```bash
   cd scenario-1-basic-eks
   terraform init
   terraform apply
   ```

3. **Configure kubectl**
   ```bash
   aws eks update-kubeconfig --region us-east-1 --name demo-eks-cluster
   ```

4. **Proceed through scenarios** in order

## 📖 Scenarios

### Scenario 1: Basic EKS Cluster with IAM Setup

**What it covers:**
- Creating an EKS cluster with Terraform
- Setting up IAM roles for cluster and nodes
- Using the **new** EKS Access Entry API
- Configuring cluster admin access
- Understanding authentication modes

**Key concepts:**
- ✅ EKS Access Entries (NEW)
- ✅ EKS Access Policies
- ✅ Authentication modes
- ❌ aws-auth ConfigMap (deprecated)

[📁 View Scenario →](./scenario-1-basic-eks/)

---

### Scenario 2: Developer Read-Only Access

**What it covers:**
- Granting developers limited access to EKS
- Using `AmazonEKSViewPolicy` for read-only permissions
- Implementing namespace-scoped access
- Securing role assumption with External IDs

**Key concepts:**
- IAM roles for humans
- Cluster-wide vs namespace-scoped access
- AWS managed access policies
- Comparison: Old way (ConfigMap) vs New way (Access Entries)

[📁 View Scenario →](./scenario-2-developer-access/)

---

### Scenario 3: CI/CD Pipeline Admin Access

**What it covers:**
- Configuring GitHub Actions with OIDC (keyless auth)
- Setting up GitLab CI integration
- Traditional CI/CD (Jenkins) with IAM roles
- Implementing security best practices

**Key concepts:**
- OIDC providers for CI/CD
- Temporary credentials vs long-lived keys
- Repository/project restrictions
- CI/CD deployment workflows

**Supports:**
- ✅ GitHub Actions
- ✅ GitLab CI
- ✅ Jenkins / CircleCI
- ✅ Any CI/CD system

[📁 View Scenario →](./scenario-3-cicd-access/)

---

### Scenario 4: IAM Roles for Service Accounts (IRSA)

**What it covers:**
- Setting up OIDC provider for EKS
- Creating IAM roles for Kubernetes service accounts
- Granting pods access to S3, DynamoDB, Secrets Manager
- Implementing least privilege access

**Key concepts:**
- IRSA architecture and benefits
- OIDC token exchange
- Service account annotations
- Fine-grained permissions per pod

**Includes working app:**
- Flask REST API
- S3 file operations
- DynamoDB CRUD operations
- Secrets Manager integration

[📁 View Scenario →](./scenario-4-irsa/)

---

### Sample Application

**Working Python app demonstrating IRSA:**
- Complete REST API with multiple endpoints
- Dockerfile and Kubernetes manifests
- Real-world examples of AWS service access

[📁 View Application →](./lambda-app/)

## 🔑 Key Differences: Old vs New Approach

### Old Way: aws-auth ConfigMap

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: aws-auth
  namespace: kube-system
data:
  mapRoles: |
    - rolearn: arn:aws:iam::123456789012:role/developer
      username: developer
      groups:
        - system:masters
```

**Limitations:**
- ❌ Manual ConfigMap editing
- ❌ Error-prone YAML syntax
- ❌ Requires cluster access to modify
- ❌ No fine-grained policy control
- ❌ Limited audit capabilities

### New Way: EKS Access Entries

```hcl
resource "aws_eks_access_entry" "developer" {
  cluster_name  = aws_eks_cluster.main.name
  principal_arn = aws_iam_role.developer.arn
  type          = "STANDARD"
}

resource "aws_eks_access_policy_association" "developer" {
  cluster_name  = aws_eks_cluster.main.name
  principal_arn = aws_iam_role.developer.arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSViewPolicy"

  access_scope {
    type = "cluster"
  }
}
```

**Benefits:**
- ✅ Infrastructure as Code friendly
- ✅ AWS-managed policies
- ✅ API-driven (no ConfigMap editing)
- ✅ Better audit trail via CloudTrail
- ✅ Namespace-scoped permissions
- ✅ No cluster access needed to manage

## 🏗️ Architecture Overview

```
┌─────────────────────────────────────────────────────────────────┐
│                         AWS Account                              │
│                                                                  │
│  ┌──────────────┐    ┌──────────────┐    ┌─────────────────┐  │
│  │  Admin User  │    │  Developer   │    │  CI/CD Pipeline │  │
│  │  IAM Role    │    │  IAM Role    │    │  IAM Role       │  │
│  └──────┬───────┘    └──────┬───────┘    └────────┬────────┘  │
│         │                   │                      │            │
│         │  Access Entry     │  Access Entry        │  Access    │
│         │  (Admin Policy)   │  (View Policy)       │  Entry     │
│         └───────────────────┴──────────────────────┘            │
│                             │                                    │
│                             ▼                                    │
│              ┌──────────────────────────────────┐               │
│              │         EKS Cluster              │               │
│              │  - Control Plane                 │               │
│              │  - OIDC Provider                 │               │
│              │  - Access Entry API              │               │
│              └──────────────┬───────────────────┘               │
│                             │                                    │
│                             ▼                                    │
│              ┌──────────────────────────────────┐               │
│              │         Worker Nodes             │               │
│              │                                  │               │
│              │  ┌──────────┐  ┌──────────┐    │               │
│              │  │ Pod + SA │  │ Pod + SA │    │               │
│              │  │ (IRSA)   │  │ (IRSA)   │    │               │
│              │  └────┬─────┘  └────┬─────┘    │               │
│              └───────┼─────────────┼──────────┘               │
│                      │             │                            │
└──────────────────────┼─────────────┼────────────────────────────┘
                       │             │
                       ▼             ▼
              ┌─────────────┐  ┌──────────────┐
              │     S3      │  │  DynamoDB    │
              └─────────────┘  └──────────────┘
```

## 🎓 Learning Path

### Beginner
1. Start with **Scenario 1** to understand EKS basics
2. Move to **Scenario 2** for user access patterns
3. Learn authentication vs authorization concepts

### Intermediate
1. Explore **Scenario 3** for CI/CD integration
2. Understand OIDC-based authentication
3. Compare different CI/CD approaches

### Advanced
1. Master **Scenario 4** for IRSA
2. Deploy the sample application
3. Implement custom access policies
4. Design production-grade IAM architecture

## 💰 Cost Estimation

Running all scenarios concurrently:

| Resource | Cost (Monthly) |
|----------|---------------|
| EKS Cluster | ~$73 |
| EC2 Instances (2x t3.medium) | ~$60 |
| NAT Gateway | ~$32 |
| S3 Storage | <$1 |
| DynamoDB | <$1 |
| **Total** | **~$166** |

**Cost-saving tips:**
- Use `t3.medium` instances (included in estimates)
- Run scenarios one at a time
- Destroy resources when not in use
- Consider AWS Free Tier eligibility

## 🛡️ Security Best Practices

### ✅ Do's

- **Use IRSA** for pod-to-AWS authentication
- **Enable CloudTrail** for audit logging
- **Implement least privilege** access policies
- **Use namespace-scoped** permissions when possible
- **Enable MFA** for sensitive operations
- **Rotate credentials** regularly
- **Use OIDC** for CI/CD authentication

### ❌ Don'ts

- **Don't use wildcard** (`*`) in IAM policies
- **Don't share IAM credentials** between teams
- **Don't grant cluster-admin** access unnecessarily
- **Don't store credentials** in code or ConfigMaps
- **Don't skip External IDs** for cross-account access
- **Don't use long-lived** access keys when OIDC is available

## 🔍 Troubleshooting

### Common Issues

#### "You must be logged in to the server (Unauthorized)"
```bash
# Solution: Update kubeconfig
aws eks update-kubeconfig --region us-east-1 --name demo-eks-cluster

# Verify AWS credentials
aws sts get-caller-identity
```

#### "Access Denied" when assuming role
```bash
# Check role trust policy
aws iam get-role --role-name <role-name>

# Verify you're using correct External ID
aws sts assume-role --role-arn <arn> --role-session-name test --external-id <id>
```

#### IRSA not working
```bash
# Verify OIDC provider exists
aws iam list-open-id-connect-providers

# Check service account annotation
kubectl get sa <sa-name> -n <namespace> -o yaml

# Verify pod has environment variables
kubectl exec -it <pod> -- env | grep AWS
```

## 🧹 Cleanup

To avoid ongoing charges, destroy resources after testing:

```bash
# Destroy each scenario
cd scenario-4-irsa && terraform destroy
cd ../scenario-3-cicd-access && terraform destroy
cd ../scenario-2-developer-access && terraform destroy
cd ../scenario-1-basic-eks && terraform destroy
```

## 📚 Additional Resources

### Official Documentation
- [EKS User Guide](https://docs.aws.amazon.com/eks/latest/userguide/)
- [IAM Roles for Service Accounts](https://docs.aws.amazon.com/eks/latest/userguide/iam-roles-for-service-accounts.html)
- [EKS Access Entries](https://docs.aws.amazon.com/eks/latest/userguide/access-entries.html)
- [Kubernetes RBAC](https://kubernetes.io/docs/reference/access-authn-authz/rbac/)

### Related Repos
- [AWS EKS Blueprints](https://github.com/aws-ia/terraform-aws-eks-blueprints)
- [Terraform AWS EKS](https://github.com/terraform-aws-modules/terraform-aws-eks)

### Community
- [AWS Containers Blog](https://aws.amazon.com/blogs/containers/)
- [EKS Best Practices Guide](https://aws.github.io/aws-eks-best-practices/)

## 🤝 Contributing

Contributions are welcome! Please:
1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Test thoroughly
5. Submit a pull request

## 📝 License

This project is licensed under the MIT License - see the LICENSE file for details.

## 👤 Author

**Md Nur Ahmed**

- GitHub: [@YOUR_USERNAME](https://github.com/YOUR_USERNAME)
- Dev.to: [@YOUR_USERNAME](https://dev.to/YOUR_USERNAME)
- LinkedIn: [Your Profile](https://linkedin.com/in/YOUR_PROFILE)

## ⭐ Show Your Support

If this project helped you, please give it a ⭐️!

---

**Made with ❤️ for the AWS and Kubernetes community**
