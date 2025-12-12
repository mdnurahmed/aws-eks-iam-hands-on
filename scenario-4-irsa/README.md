# Scenario 4: IAM Roles for Service Accounts (IRSA)

## Overview
This scenario demonstrates how Kubernetes pods can securely access AWS services using IRSA (IAM Roles for Service Accounts). This is the recommended way to grant AWS permissions to your applications running in EKS.

## What You'll Learn
- How IRSA works with EKS OIDC provider
- Setting up OIDC provider for your EKS cluster
- Creating IAM roles that can be assumed by Kubernetes service accounts
- Granting pods access to S3, DynamoDB, and Secrets Manager
- Best practices for fine-grained permissions
- Testing IRSA functionality

## Why IRSA?

### ❌ Old Way: Node IAM Roles
```
┌──────────────────────────┐
│      EC2 Node            │
│  ┌────────────────────┐  │
│  │  Pod A (needs S3)  │  │
│  └────────────────────┘  │
│  ┌────────────────────┐  │
│  │  Pod B (needs DDB) │  │
│  └────────────────────┘  │
│         ↓                 │
│   Shared Node Role        │
│   (S3 + DDB access)       │
└──────────────────────────┘

Problems:
- All pods share the same permissions
- Violates principle of least privilege
- Hard to audit which pod accessed what
```

### ✅ New Way: IRSA
```
┌──────────────────────────────────────────────────────────┐
│                      EKS Cluster                          │
│                                                           │
│  ┌────────────────────┐      ┌─────────────────────┐   │
│  │  Pod A             │      │  Pod B              │   │
│  │  ServiceAccount: A │      │  ServiceAccount: B  │   │
│  └─────────┬──────────┘      └──────────┬──────────┘   │
│            │                             │               │
└────────────┼─────────────────────────────┼───────────────┘
             │                             │
             │ OIDC Token                  │ OIDC Token
             ▼                             ▼
┌────────────────────────┐    ┌────────────────────────┐
│   IAM Role A           │    │   IAM Role B           │
│   (S3 access only)     │    │   (DDB access only)    │
└────────────────────────┘    └────────────────────────┘

Benefits:
- Each pod has its own IAM role
- Fine-grained permissions
- Better security and audit trail
- No long-lived credentials
```

## Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                          EKS Cluster                             │
│                                                                  │
│  Namespace: irsa-demo                                           │
│                                                                  │
│  ┌──────────────────┐  ┌──────────────────┐  ┌──────────────┐ │
│  │ Pod: s3-app      │  │ Pod: db-app      │  │ Pod: api-app │ │
│  │ SA: s3-access-sa │  │ SA: dynamodb-sa  │  │ SA: secrets-sa│ │
│  └────────┬─────────┘  └────────┬─────────┘  └──────┬───────┘ │
│           │                     │                    │          │
│           │ Assumes             │ Assumes            │ Assumes  │
└───────────┼─────────────────────┼────────────────────┼──────────┘
            │                     │                    │
            │                     │                    │
            │  ┌──────────────────┴────────────────────┤
            │  │         OIDC Provider                 │
            │  │  token.oidc.eks.region.amazonaws.com  │
            │  └──────────────────┬────────────────────┤
            │                     │                    │
            ▼                     ▼                    ▼
┌─────────────────┐   ┌──────────────────┐   ┌─────────────────┐
│  IAM Role       │   │  IAM Role        │   │  IAM Role       │
│  s3-access      │   │  dynamodb-access │   │  secrets-access │
│                 │   │                  │   │                 │
│  ↓              │   │  ↓               │   │  ↓              │
│  S3 Policy      │   │  DynamoDB Policy │   │  Secrets Policy │
└────────┬────────┘   └────────┬─────────┘   └────────┬────────┘
         │                     │                       │
         ▼                     ▼                       ▼
┌─────────────────┐   ┌──────────────────┐   ┌─────────────────┐
│   S3 Bucket     │   │  DynamoDB Table  │   │ Secrets Manager │
└─────────────────┘   └──────────────────┘   └─────────────────┘
```

## How IRSA Works

1. **Pod starts** with a ServiceAccount annotation
2. **EKS mutating webhook** injects AWS credentials as environment variables
3. **Pod assumes IAM role** using the OIDC token
4. **AWS validates** the token with the OIDC provider
5. **Temporary credentials** are provided to the pod
6. **Pod accesses AWS services** with those credentials

## Prerequisites
- Existing EKS cluster (from Scenario 1)
- AWS CLI configured
- kubectl installed
- Terraform >= 1.0

## Usage

### 1. Initialize and Apply
```bash
terraform init
terraform apply
```

This will create:
- OIDC provider for your EKS cluster
- S3 bucket, DynamoDB table, and Secrets Manager secret
- Three IAM roles (one for each AWS service)
- Three Kubernetes service accounts
- Kubernetes namespace `irsa-demo`

### 2. Verify OIDC Provider
```bash
# Get OIDC provider ARN
aws iam list-open-id-connect-providers

# Verify it matches your cluster
kubectl cluster-info
```

### 3. Test S3 Access

#### Create Test Pod
```bash
kubectl apply -f - <<EOF
apiVersion: v1
kind: Pod
metadata:
  name: s3-test-pod
  namespace: irsa-demo
spec:
  serviceAccountName: s3-access-sa
  containers:
  - name: aws-cli
    image: amazon/aws-cli:latest
    command: ["sleep", "3600"]
EOF
```

#### Test S3 Operations
```bash
# Wait for pod to be ready
kubectl wait --for=condition=ready pod/s3-test-pod -n irsa-demo

# Check environment variables (injected by EKS)
kubectl exec -it s3-test-pod -n irsa-demo -- env | grep AWS

# You should see:
# AWS_ROLE_ARN=arn:aws:iam::123456789012:role/demo-eks-cluster-s3-access-role
# AWS_WEB_IDENTITY_TOKEN_FILE=/var/run/secrets/eks.amazonaws.com/serviceaccount/token

# List bucket (should work)
kubectl exec -it s3-test-pod -n irsa-demo -- \
  aws s3 ls s3://$(terraform output -raw s3_bucket_name)/

# Upload a file (should work)
kubectl exec -it s3-test-pod -n irsa-demo -- \
  aws s3 cp /etc/hostname s3://$(terraform output -raw s3_bucket_name)/test.txt

# Try to list all buckets (should fail - not in policy)
kubectl exec -it s3-test-pod -n irsa-demo -- \
  aws s3 ls
# Error: Access Denied
```

### 4. Test DynamoDB Access

#### Create Test Pod
```bash
kubectl apply -f - <<EOF
apiVersion: v1
kind: Pod
metadata:
  name: dynamodb-test-pod
  namespace: irsa-demo
spec:
  serviceAccountName: dynamodb-access-sa
  containers:
  - name: aws-cli
    image: amazon/aws-cli:latest
    command: ["sleep", "3600"]
EOF
```

#### Test DynamoDB Operations
```bash
# Wait for pod to be ready
kubectl wait --for=condition=ready pod/dynamodb-test-pod -n irsa-demo

# Put an item
kubectl exec -it dynamodb-test-pod -n irsa-demo -- \
  aws dynamodb put-item \
    --table-name $(terraform output -raw dynamodb_table_name) \
    --item '{"id":{"S":"user-123"},"name":{"S":"John Doe"},"email":{"S":"john@example.com"}}'

# Get the item
kubectl exec -it dynamodb-test-pod -n irsa-demo -- \
  aws dynamodb get-item \
    --table-name $(terraform output -raw dynamodb_table_name) \
    --key '{"id":{"S":"user-123"}}'

# Try to delete the table (should fail - not in policy)
kubectl exec -it dynamodb-test-pod -n irsa-demo -- \
  aws dynamodb delete-table \
    --table-name $(terraform output -raw dynamodb_table_name)
# Error: Access Denied
```

### 5. Test Secrets Manager Access

#### Create Test Pod
```bash
kubectl apply -f - <<EOF
apiVersion: v1
kind: Pod
metadata:
  name: secrets-test-pod
  namespace: irsa-demo
spec:
  serviceAccountName: secrets-access-sa
  containers:
  - name: aws-cli
    image: amazon/aws-cli:latest
    command: ["sleep", "3600"]
EOF
```

#### Test Secrets Operations
```bash
# Wait for pod to be ready
kubectl wait --for=condition=ready pod/secrets-test-pod -n irsa-demo

# Get secret value (should work)
kubectl exec -it secrets-test-pod -n irsa-demo -- \
  aws secretsmanager get-secret-value \
    --secret-id demo-eks-cluster/app-config

# Try to delete the secret (should fail - not in policy)
kubectl exec -it secrets-test-pod -n irsa-demo -- \
  aws secretsmanager delete-secret \
    --secret-id demo-eks-cluster/app-config
# Error: Access Denied
```

## Key Components

### OIDC Provider
```hcl
resource "aws_iam_openid_connect_provider" "cluster" {
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = [data.tls_certificate.cluster.certificates[0].sha1_fingerprint]
  url             = data.aws_eks_cluster.cluster.identity[0].oidc[0].issuer
}
```

### IAM Role Trust Policy
```hcl
assume_role_policy = jsonencode({
  Version = "2012-10-17"
  Statement = [{
    Effect = "Allow"
    Principal = {
      Federated = aws_iam_openid_connect_provider.cluster.arn
    }
    Action = "sts:AssumeRoleWithWebIdentity"
    Condition = {
      StringEquals = {
        # Only allow specific service account
        "${local.oidc_provider_url}:sub" = "system:serviceaccount:${namespace}:${service_account}"
        "${local.oidc_provider_url}:aud" = "sts.amazonaws.com"
      }
    }
  }]
})
```

### Kubernetes Service Account
```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: s3-access-sa
  namespace: irsa-demo
  annotations:
    # This annotation links the SA to the IAM role
    eks.amazonaws.com/role-arn: arn:aws:iam::123456789012:role/s3-access-role
```

### Pod Using Service Account
```yaml
apiVersion: v1
kind: Pod
metadata:
  name: app-pod
spec:
  serviceAccountName: s3-access-sa  # Reference the service account
  containers:
  - name: app
    image: my-app:latest
```

## Real-World Application Example

See the `../lambda-app` directory for a complete Python application that:
- Uploads files to S3
- Stores metadata in DynamoDB
- Retrieves configuration from Secrets Manager
- All using IRSA for authentication

## Security Best Practices

### 1. Least Privilege
```hcl
# ✅ Good: Specific resource
Resource = "arn:aws:s3:::my-specific-bucket/*"

# ❌ Bad: All resources
Resource = "*"
```

### 2. Namespace Isolation
```hcl
# Only allow service accounts from specific namespace
"${oidc_url}:sub" = "system:serviceaccount:production:app-sa"
```

### 3. Audit with CloudTrail
```bash
# View API calls made by IRSA roles
aws cloudtrail lookup-events \
  --lookup-attributes AttributeKey=Username,AttributeValue=demo-eks-cluster-s3-access-role
```

### 4. Use Conditions
```hcl
Condition = {
  StringEquals = {
    "${oidc_url}:sub" = "system:serviceaccount:${namespace}:${sa}"
    "${oidc_url}:aud" = "sts.amazonaws.com"
  }
  IpAddress = {
    "aws:SourceIp" = ["10.0.0.0/16"]  # Only from VPC
  }
}
```

### 5. Session Duration
```hcl
resource "aws_iam_role" "app" {
  # ... other config
  max_session_duration = 3600  # 1 hour
}
```

## Troubleshooting

### Issue: Pod can't assume role
**Check:**
```bash
# Verify service account has annotation
kubectl get sa s3-access-sa -n irsa-demo -o yaml

# Check pod environment variables
kubectl exec -it s3-test-pod -n irsa-demo -- env | grep AWS

# Verify OIDC token exists
kubectl exec -it s3-test-pod -n irsa-demo -- cat /var/run/secrets/eks.amazonaws.com/serviceaccount/token
```

### Issue: Access Denied
**Check:**
```bash
# Verify role trust policy
aws iam get-role --role-name demo-eks-cluster-s3-access-role

# Check policy permissions
aws iam list-attached-role-policies --role-name demo-eks-cluster-s3-access-role

# Test with AWS CLI
kubectl exec -it s3-test-pod -n irsa-demo -- \
  aws sts get-caller-identity
```

### Issue: OIDC provider not working
**Check:**
```bash
# Verify OIDC provider exists
aws iam list-open-id-connect-providers

# Check cluster OIDC issuer
aws eks describe-cluster --name demo-eks-cluster \
  --query 'cluster.identity.oidc.issuer' --output text

# Verify thumbprint
aws iam get-open-id-connect-provider \
  --open-id-connect-provider-arn <arn>
```

## Comparison: IRSA vs Other Methods

| Method | Security | Complexity | Audit | Rotation | Best For |
|--------|----------|------------|-------|----------|----------|
| **IRSA** | ✅ High | Medium | ✅ Excellent | ✅ Automatic | Production |
| **Node Role** | ❌ Low | Low | ❌ Poor | ✅ Automatic | Simple apps |
| **Access Keys** | ❌ Very Low | Low | ⚠️ Manual | ❌ Manual | Never use |
| **EC2 Instance Profile** | ⚠️ Medium | Low | ⚠️ Fair | ✅ Automatic | Legacy |

## Cleanup
```bash
# Delete test pods
kubectl delete pod s3-test-pod dynamodb-test-pod secrets-test-pod -n irsa-demo

# Destroy infrastructure
terraform destroy
```

## Next Steps
- Deploy a real application using IRSA
- Implement secret rotation with AWS Secrets Manager
- Set up monitoring and alerts for IAM role usage
- Explore CSI driver for mounting secrets as volumes
- Implement pod identity (successor to IRSA)
