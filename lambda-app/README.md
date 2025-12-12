# IRSA Demo Application

A sample Flask application demonstrating how to use IAM Roles for Service Accounts (IRSA) to access AWS services from EKS.

## Features

This application demonstrates:
- 📦 **S3 Access**: Upload, download, and list files
- 🗄️ **DynamoDB Access**: Create and retrieve items
- 🔐 **Secrets Manager Access**: Retrieve application configuration
- 🔄 **Full Workflow**: Complete example using all three services

## Prerequisites

- EKS cluster with OIDC provider (from Scenario 1)
- IRSA configured (from Scenario 4)
- Docker for building the image
- kubectl configured to access your cluster

## Quick Start

### 1. Build and Push Docker Image

```bash
# Set your AWS account ID and region
export AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
export AWS_REGION=us-east-1
export ECR_REPO="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/irsa-demo-app"

# Create ECR repository
aws ecr create-repository --repository-name irsa-demo-app --region ${AWS_REGION}

# Login to ECR
aws ecr get-login-password --region ${AWS_REGION} | docker login --username AWS --password-stdin ${ECR_REPO}

# Build and push
docker build -t irsa-demo-app:latest .
docker tag irsa-demo-app:latest ${ECR_REPO}:latest
docker push ${ECR_REPO}:latest
```

### 2. Update Kubernetes Manifest

Edit `k8s-deployment.yaml` and update:
- `ACCOUNT_ID` with your AWS account ID
- `CLUSTER_NAME` with your cluster name
- Image repository URL
- Bucket name, table name, and secret name (get from Terraform outputs)

```bash
# Get values from Terraform
cd ../scenario-4-irsa
terraform output
```

### 3. Deploy to EKS

```bash
kubectl apply -f k8s-deployment.yaml
```

### 4. Verify Deployment

```bash
# Check pods are running
kubectl get pods -n irsa-demo

# Check service account
kubectl get sa irsa-demo-sa -n irsa-demo -o yaml

# View logs
kubectl logs -n irsa-demo -l app=irsa-demo-app --tail=50
```

## API Endpoints

### Health Check
```bash
kubectl port-forward -n irsa-demo svc/irsa-demo-app 8080:80

curl http://localhost:8080/health
```

### Check AWS Identity
```bash
curl http://localhost:8080/whoami
```

Expected response:
```json
{
  "account": "123456789012",
  "arn": "arn:aws:sts::123456789012:assumed-role/demo-eks-cluster-s3-access-role/...",
  "user_id": "AROA..."
}
```

### S3 Operations

#### Upload File
```bash
curl -X POST http://localhost:8080/s3/upload \
  -H "Content-Type: application/json" \
  -d '{
    "file_name": "test.txt",
    "content": "Hello from IRSA!"
  }'
```

#### List Files
```bash
curl http://localhost:8080/s3/list
```

#### Download File
```bash
curl http://localhost:8080/s3/download/test.txt
```

### DynamoDB Operations

#### Create Item
```bash
curl -X POST http://localhost:8080/dynamodb/item \
  -H "Content-Type: application/json" \
  -d '{
    "id": "user-123",
    "data": {
      "name": "John Doe",
      "email": "john@example.com"
    }
  }'
```

#### Get Item
```bash
curl http://localhost:8080/dynamodb/item/user-123
```

#### List All Items
```bash
curl http://localhost:8080/dynamodb/items
```

### Secrets Manager

#### Get Secret
```bash
curl http://localhost:8080/secrets/config
```

### Complete Workflow

```bash
curl -X POST http://localhost:8080/demo/full-workflow \
  -H "Content-Type: application/json" \
  -d '{
    "workflow_id": "demo-001",
    "content": "This is a complete workflow demo!"
  }'
```

This will:
1. Retrieve config from Secrets Manager
2. Upload content to S3
3. Store metadata in DynamoDB

## Local Development

### Run Locally (with AWS Credentials)

```bash
# Install dependencies
pip install -r requirements.txt

# Set environment variables
export S3_BUCKET_NAME=your-bucket
export DYNAMODB_TABLE_NAME=your-table
export SECRET_NAME=your-secret

# Run the app
python app.py
```

### Run with Docker

```bash
docker build -t irsa-demo-app:latest .

docker run -p 8080:8080 \
  -e S3_BUCKET_NAME=your-bucket \
  -e DYNAMODB_TABLE_NAME=your-table \
  -e SECRET_NAME=your-secret \
  -e AWS_ACCESS_KEY_ID=your-key \
  -e AWS_SECRET_ACCESS_KEY=your-secret \
  irsa-demo-app:latest
```

## How IRSA Works in This App

1. **Kubernetes Service Account** (`irsa-demo-sa`) is annotated with the IAM role ARN
2. **EKS Pod Identity Webhook** injects AWS credentials as environment variables:
   - `AWS_ROLE_ARN`: The IAM role to assume
   - `AWS_WEB_IDENTITY_TOKEN_FILE`: Path to the OIDC token
3. **boto3** automatically uses these credentials to assume the role
4. **Application** makes AWS API calls with temporary credentials

### Verification

Check the injected environment variables:
```bash
kubectl exec -it -n irsa-demo $(kubectl get pod -n irsa-demo -l app=irsa-demo-app -o jsonpath='{.items[0].metadata.name}') -- env | grep AWS
```

You should see:
```
AWS_ROLE_ARN=arn:aws:iam::123456789012:role/demo-eks-cluster-s3-access-role
AWS_WEB_IDENTITY_TOKEN_FILE=/var/run/secrets/eks.amazonaws.com/serviceaccount/token
AWS_REGION=us-east-1
```

## Troubleshooting

### Issue: Access Denied

**Check service account annotation:**
```bash
kubectl get sa irsa-demo-sa -n irsa-demo -o yaml
```

**Verify IAM role trust policy:**
```bash
aws iam get-role --role-name demo-eks-cluster-s3-access-role
```

### Issue: Pod not starting

**Check logs:**
```bash
kubectl logs -n irsa-demo -l app=irsa-demo-app --tail=100
```

**Check events:**
```bash
kubectl get events -n irsa-demo --sort-by='.lastTimestamp'
```

### Issue: Image pull errors

**Verify ECR permissions:**
```bash
# Update node IAM role with ECR permissions
aws iam attach-role-policy \
  --role-name <node-role-name> \
  --policy-arn arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly
```

## Cleanup

```bash
kubectl delete -f k8s-deployment.yaml
```

## Next Steps

- Add metrics and monitoring with Prometheus
- Implement distributed tracing with X-Ray
- Add caching layer with ElastiCache
- Implement circuit breakers for resilience
- Add request validation and rate limiting
