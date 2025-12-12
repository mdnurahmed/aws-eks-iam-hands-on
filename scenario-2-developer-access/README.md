# Scenario 2: Developer Read-Only Access with EKS Access Entries

## Overview
This scenario demonstrates how to grant developers read-only access to an EKS cluster using the new EKS Access Entry API and the `AmazonEKSViewPolicy` managed access policy.

## What You'll Learn
- Creating IAM roles for limited EKS access
- Using EKS Access Entries to grant specific permissions
- Implementing the principle of least privilege
- Configuring namespace-scoped vs cluster-scoped access
- Testing read-only permissions
- Securing role assumption with External IDs

## Architecture
```
┌─────────────────────────────────────────────────────────────┐
│                         AWS Account                          │
│                                                              │
│  ┌─────────────┐                                            │
│  │ Developer   │                                            │
│  │ IAM User    │                                            │
│  └──────┬──────┘                                            │
│         │ sts:AssumeRole                                    │
│         │ (with ExternalId)                                 │
│         ▼                                                    │
│  ┌─────────────────┐         ┌──────────────────────────┐  │
│  │  Developer      │         │      EKS Cluster         │  │
│  │     Role        │────────▶│  - Access Entry          │  │
│  │                 │  Access │  - AmazonEKSViewPolicy   │  │
│  └─────────────────┘  Entry  │  - Read-Only Access      │  │
│         │                     └──────────────────────────┘  │
│         │                                                    │
│         │ Allowed:                                          │
│         │ ✅ kubectl get pods                               │
│         │ ✅ kubectl get nodes                              │
│         │ ✅ kubectl describe <resource>                    │
│         │                                                    │
│         │ Denied:                                           │
│         │ ❌ kubectl create/delete/update                   │
│         │ ❌ kubectl exec                                   │
│         │ ❌ kubectl logs (if configured)                   │
└─────────────────────────────────────────────────────────────┘
```

## Prerequisites
- Existing EKS cluster (from Scenario 1)
- AWS CLI configured
- kubectl installed
- Terraform >= 1.0

## Usage

### 1. Update Variables
Edit `terraform.tfvars` or provide variables:
```hcl
cluster_name = "demo-eks-cluster"
developer_principal_arns = [
  "arn:aws:iam::123456789012:root"  # Replace with your account ID
]
access_scope_type = "cluster"  # or "namespace" for limited scope
```

### 2. Initialize and Apply
```bash
terraform init
terraform apply
```

### 3. Assume Developer Role
```bash
# Assume the role
CREDENTIALS=$(aws sts assume-role \
  --role-arn $(terraform output -raw developer_role_arn) \
  --role-session-name developer-session \
  --external-id eks-developer-external-id \
  --query 'Credentials' \
  --output json)

# Export credentials
export AWS_ACCESS_KEY_ID=$(echo $CREDENTIALS | jq -r '.AccessKeyId')
export AWS_SECRET_ACCESS_KEY=$(echo $CREDENTIALS | jq -r '.SecretAccessKey')
export AWS_SESSION_TOKEN=$(echo $CREDENTIALS | jq -r '.SessionToken')
```

### 4. Configure kubectl
```bash
aws eks update-kubeconfig --region us-east-1 --name demo-eks-cluster
```

### 5. Test Read Access
These commands should **succeed**:
```bash
# List all pods
kubectl get pods -A

# List nodes
kubectl get nodes

# Describe a node
kubectl describe node <node-name>

# View deployments
kubectl get deployments -A

# View services
kubectl get svc -A
```

### 6. Test Write Access (Should Fail)
These commands should **fail** with permission denied:
```bash
# Try to create a pod
kubectl run test-pod --image=nginx
# Error: pods is forbidden: User "..." cannot create resource "pods"

# Try to delete a pod
kubectl delete pod <pod-name>
# Error: pods is forbidden: User "..." cannot delete resource "pods"

# Try to create a namespace
kubectl create namespace test
# Error: namespaces is forbidden: User "..." cannot create resource "namespaces"
```

## Access Scope Options

### Cluster-Wide Access
```hcl
access_scope_type = "cluster"
```
Grants read-only access to all namespaces.

### Namespace-Scoped Access
```hcl
access_scope_type = "namespace"
allowed_namespaces = ["default", "development"]
```
Grants read-only access only to specified namespaces.

## AWS Managed Access Policies

### AmazonEKSViewPolicy
This policy grants:
- ✅ Read access to all Kubernetes resources
- ✅ List, get, and describe operations
- ❌ No create, update, or delete permissions
- ❌ No exec or port-forward access

### Equivalent Kubernetes RBAC
The `AmazonEKSViewPolicy` is equivalent to binding a user to the `view` ClusterRole:
```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: developer-view
subjects:
- kind: User
  name: developer-role
  apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: ClusterRole
  name: view  # Built-in Kubernetes ClusterRole
  apiGroup: rbac.authorization.k8s.io
```

## Security Best Practices

### 1. External ID
Always use an External ID when allowing cross-account or external access:
```hcl
Condition = {
  StringEquals = {
    "sts:ExternalId" = "unique-external-id"
  }
}
```

### 2. IAM Policy Boundaries
Consider adding permission boundaries to limit maximum permissions:
```hcl
resource "aws_iam_role" "developer" {
  # ... other configuration
  permissions_boundary = "arn:aws:iam::aws:policy/PowerUserAccess"
}
```

### 3. Session Duration
Limit the session duration for assumed roles:
```hcl
resource "aws_iam_role" "developer" {
  # ... other configuration
  max_session_duration = 3600  # 1 hour
}
```

### 4. MFA Requirement
Add MFA requirement for sensitive operations:
```hcl
Condition = {
  Bool = {
    "aws:MultiFactorAuthPresent" = "true"
  }
}
```

## Comparison: Old vs New Approach

### Old Way (aws-auth ConfigMap)
```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: aws-auth
  namespace: kube-system
data:
  mapRoles: |
    - rolearn: arn:aws:iam::123456789012:role/developer-role
      username: developer
      groups:
        - view  # Custom group
```

**Limitations:**
- Manual ConfigMap management
- No fine-grained policy control
- Requires kubectl access to modify
- Error-prone YAML editing

### New Way (Access Entries)
```hcl
resource "aws_eks_access_entry" "developer" {
  cluster_name  = var.cluster_name
  principal_arn = aws_iam_role.developer.arn
  type          = "STANDARD"
}

resource "aws_eks_access_policy_association" "developer_view" {
  cluster_name  = var.cluster_name
  principal_arn = aws_iam_role.developer.arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSViewPolicy"

  access_scope {
    type = "cluster"
  }
}
```

**Benefits:**
- Infrastructure as Code friendly
- AWS-managed policies
- API-driven (no ConfigMap editing)
- Better audit trail via CloudTrail
- Namespace-scoped permissions
- No cluster access needed to manage

## Troubleshooting

### Issue: "You must be logged in to the server (Unauthorized)"
**Solution:** Verify your AWS credentials and role assumption:
```bash
aws sts get-caller-identity
```

### Issue: "error: You must be logged in to the server (the server has asked for the client to provide credentials)"
**Solution:** Update kubeconfig:
```bash
aws eks update-kubeconfig --region us-east-1 --name demo-eks-cluster
```

### Issue: Access entry not working
**Solution:** Check the access entry status:
```bash
aws eks describe-access-entry \
  --cluster-name demo-eks-cluster \
  --principal-arn <role-arn>
```

## Cleanup
```bash
terraform destroy
```

## Next Steps
- Proceed to Scenario 3 for CI/CD pipeline admin access
- Explore Scenario 4 for IRSA implementation
- Learn about custom access policies for fine-grained control
