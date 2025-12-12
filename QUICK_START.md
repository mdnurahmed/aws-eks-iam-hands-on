# Quick Start Guide

Get up and running with EKS IAM in under 30 minutes!

## Prerequisites Checklist

- [ ] AWS Account
- [ ] AWS CLI installed and configured
- [ ] Terraform >= 1.0 installed
- [ ] kubectl installed
- [ ] ~$170/month budget for AWS resources

## Step-by-Step Setup

### 1. Clone Repository

```bash
git clone https://github.com/YOUR_USERNAME/eks-iam-hands-on.git
cd eks-iam-hands-on
```

### 2. Configure AWS Credentials

```bash
aws configure
```

Enter your:
- AWS Access Key ID
- AWS Secret Access Key
- Default region: `us-east-1`
- Default output format: `json`

### 3. Deploy Scenario 1 (EKS Cluster)

**Time: ~15 minutes**

```bash
cd scenario-1-basic-eks

# Review variables
cat variables.tf

# Optional: Create terraform.tfvars for custom values
cat > terraform.tfvars <<EOF
cluster_name = "my-eks-cluster"
aws_region = "us-east-1"
EOF

# Initialize Terraform
terraform init

# Preview changes
terraform plan

# Deploy
terraform apply

# Type 'yes' when prompted
```

**Expected output:**
```
Apply complete! Resources: 45 added, 0 changed, 0 destroyed.

Outputs:
cluster_endpoint = "https://ABC123.gr7.us-east-1.eks.amazonaws.com"
cluster_name = "demo-eks-cluster"
configure_kubectl = "aws eks update-kubeconfig --region us-east-1 --name demo-eks-cluster"
```

### 4. Configure kubectl

```bash
# Use the command from Terraform output
aws eks update-kubeconfig --region us-east-1 --name demo-eks-cluster
```

### 5. Verify Cluster Access

```bash
# Check nodes
kubectl get nodes

# Expected output:
# NAME                         STATUS   ROLES    AGE   VERSION
# ip-10-0-1-123.ec2.internal   Ready    <none>   5m    v1.28.x
# ip-10-0-2-456.ec2.internal   Ready    <none>   5m    v1.28.x

# Check all pods
kubectl get pods -A

# Check your identity
kubectl auth whoami
```

### 6. Deploy Scenario 2 (Developer Access)

**Time: ~3 minutes**

```bash
cd ../scenario-2-developer-access

# Update terraform.tfvars
cat > terraform.tfvars <<EOF
cluster_name = "demo-eks-cluster"
developer_principal_arns = [
  "arn:aws:iam::$(aws sts get-caller-identity --query Account --output text):root"
]
EOF

terraform init
terraform apply
```

### 7. Test Developer Access

```bash
# Assume developer role
ROLE_ARN=$(terraform output -raw developer_role_arn)

CREDENTIALS=$(aws sts assume-role \
  --role-arn $ROLE_ARN \
  --role-session-name dev-test \
  --external-id eks-developer-external-id \
  --query 'Credentials' \
  --output json)

# Export credentials (in a new terminal or save current ones)
export AWS_ACCESS_KEY_ID=$(echo $CREDENTIALS | jq -r '.AccessKeyId')
export AWS_SECRET_ACCESS_KEY=$(echo $CREDENTIALS | jq -r '.SecretAccessKey')
export AWS_SESSION_TOKEN=$(echo $CREDENTIALS | jq -r '.SessionToken')

# Test read access
kubectl get pods -A  # Should work

# Test write access
kubectl create deployment test --image=nginx  # Should fail
```

### 8. Deploy Scenario 4 (IRSA)

**Time: ~5 minutes**

```bash
# Restore your original credentials
unset AWS_SESSION_TOKEN

cd ../scenario-4-irsa

terraform init
terraform apply
```

### 9. Test IRSA

```bash
# Create test pod
kubectl apply -f - <<EOF
apiVersion: v1
kind: Pod
metadata:
  name: s3-test
  namespace: irsa-demo
spec:
  serviceAccountName: s3-access-sa
  containers:
  - name: aws-cli
    image: amazon/aws-cli:latest
    command: ["sleep", "3600"]
EOF

# Wait for pod
kubectl wait --for=condition=ready pod/s3-test -n irsa-demo

# Test S3 access
BUCKET=$(cd scenario-4-irsa && terraform output -raw s3_bucket_name)

kubectl exec -it s3-test -n irsa-demo -- \
  aws s3 ls s3://$BUCKET/

# Upload a test file
kubectl exec -it s3-test -n irsa-demo -- \
  bash -c "echo 'Hello IRSA!' | aws s3 cp - s3://$BUCKET/test.txt"

# Verify
kubectl exec -it s3-test -n irsa-demo -- \
  aws s3 cp s3://$BUCKET/test.txt -
```

## Common Issues and Solutions

### Issue: "Error creating EKS Cluster: InvalidParameterException"

**Solution:** Check AWS service quotas
```bash
aws service-quotas get-service-quota \
  --service-code eks \
  --quota-code L-1194D53C
```

### Issue: "Error: error configuring Terraform AWS Provider"

**Solution:** Check AWS credentials
```bash
aws sts get-caller-identity
```

### Issue: Terraform times out waiting for cluster

**Solution:** This is normal. Cluster creation takes 10-15 minutes.

### Issue: "You must be logged in to the server"

**Solution:** Update kubeconfig
```bash
aws eks update-kubeconfig --region us-east-1 --name demo-eks-cluster
```

## Cost Management

### Check Current Costs

```bash
# Get cost estimate
aws ce get-cost-and-usage \
  --time-period Start=2024-01-01,End=2024-01-31 \
  --granularity MONTHLY \
  --metrics BlendedCost \
  --group-by Type=SERVICE
```

### Cleanup to Avoid Charges

**Important:** Destroy in reverse order!

```bash
# Scenario 4
cd scenario-4-irsa
terraform destroy -auto-approve

# Scenario 2
cd ../scenario-2-developer-access
terraform destroy -auto-approve

# Scenario 1 (this deletes the cluster)
cd ../scenario-1-basic-eks
terraform destroy -auto-approve
```

## Next Steps

1. ✅ **Read the blog post**: [BLOG_POST.md](./BLOG_POST.md)
2. ✅ **Explore scenario 3**: CI/CD integration
3. ✅ **Deploy the sample app**: [lambda-app/](./lambda-app/)
4. ✅ **Customize for your needs**: Modify Terraform variables
5. ✅ **Share feedback**: Open an issue or PR

## Useful Commands Reference

### AWS CLI

```bash
# Get cluster info
aws eks describe-cluster --name demo-eks-cluster

# List access entries
aws eks list-access-entries --cluster-name demo-eks-cluster

# Describe access entry
aws eks describe-access-entry \
  --cluster-name demo-eks-cluster \
  --principal-arn <arn>
```

### kubectl

```bash
# View current context
kubectl config current-context

# Get all resources in a namespace
kubectl get all -n irsa-demo

# Describe a pod
kubectl describe pod <pod-name> -n <namespace>

# View pod logs
kubectl logs <pod-name> -n <namespace>

# Execute command in pod
kubectl exec -it <pod-name> -n <namespace> -- bash
```

### Terraform

```bash
# Format code
terraform fmt -recursive

# Validate configuration
terraform validate

# Show outputs
terraform output

# Show specific output
terraform output -raw cluster_name

# Import existing resource
terraform import aws_eks_cluster.main demo-eks-cluster
```

## Getting Help

- **GitHub Issues**: [Report a bug](https://github.com/YOUR_USERNAME/eks-iam-hands-on/issues)
- **Discussions**: [Ask a question](https://github.com/YOUR_USERNAME/eks-iam-hands-on/discussions)
- **AWS Support**: [AWS Support Center](https://console.aws.amazon.com/support)

## Success Checklist

By the end of this guide, you should have:

- [ ] EKS cluster running
- [ ] kubectl configured and working
- [ ] Tested admin access
- [ ] Tested read-only developer access
- [ ] IRSA working with S3
- [ ] Understanding of Access Entries vs aws-auth ConfigMap

**Congratulations!** You've successfully set up a production-ready EKS IAM configuration! 🎉

---

**Time to complete:** ~30 minutes
**Cost per hour:** ~$0.23
**Difficulty:** Intermediate
