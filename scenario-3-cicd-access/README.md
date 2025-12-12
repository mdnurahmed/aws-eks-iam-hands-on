# Scenario 3: CI/CD Pipeline Admin Access to EKS

## Overview
This scenario demonstrates how to configure IAM roles for CI/CD pipelines to deploy applications to EKS clusters. It covers three popular approaches: GitHub Actions (OIDC), GitLab CI (OIDC), and traditional CI/CD systems like Jenkins.

## What You'll Learn
- Setting up OIDC providers for GitHub Actions and GitLab CI
- Configuring keyless authentication for CI/CD pipelines
- Creating IAM roles with appropriate EKS permissions
- Using EKS Access Entries for CI/CD automation
- Implementing security best practices for pipeline access
- Comparing different CI/CD authentication methods

## Architecture

### GitHub Actions (OIDC)
```
┌──────────────────────────────────────────────────────────────┐
│                      GitHub Actions                           │
│                                                               │
│  ┌──────────────┐                                            │
│  │   Workflow   │ Obtains OIDC token                         │
│  └──────┬───────┘                                            │
│         │                                                     │
└─────────┼─────────────────────────────────────────────────────┘
          │
          ▼
┌──────────────────────────────────────────────────────────────┐
│                         AWS                                   │
│                                                               │
│  ┌─────────────────────────────────────┐                    │
│  │  GitHub OIDC Provider               │                    │
│  │  token.actions.githubusercontent.com │                    │
│  └────────────┬────────────────────────┘                    │
│               │ Trust relationship                            │
│               ▼                                               │
│  ┌─────────────────────┐        ┌──────────────────────┐   │
│  │ GitHub Actions      │───────▶│   EKS Cluster        │   │
│  │     IAM Role        │ Access │   - Deploy Apps      │   │
│  │                     │ Entry  │   - Update Resources │   │
│  └─────────────────────┘        └──────────────────────┘   │
└──────────────────────────────────────────────────────────────┘
```

### Traditional CI/CD (Jenkins, CircleCI)
```
┌──────────────────────────────────────────────────────────────┐
│                    Jenkins / CircleCI                         │
│                                                               │
│  ┌──────────────┐                                            │
│  │  Pipeline    │ Has IAM user credentials                   │
│  └──────┬───────┘                                            │
│         │                                                     │
└─────────┼─────────────────────────────────────────────────────┘
          │ sts:AssumeRole
          ▼
┌──────────────────────────────────────────────────────────────┐
│                         AWS                                   │
│                                                               │
│  ┌─────────────────────┐        ┌──────────────────────┐   │
│  │  CI/CD Pipeline     │───────▶│   EKS Cluster        │   │
│  │     IAM Role        │ Access │   - Deploy Apps      │   │
│  │  + External ID      │ Entry  │   - Update Resources │   │
│  │  + IP Restriction   │        └──────────────────────┘   │
│  └─────────────────────┘                                    │
└──────────────────────────────────────────────────────────────┘
```

## Prerequisites
- Existing EKS cluster (from Scenario 1)
- GitHub repository OR GitLab project OR Jenkins/CI server
- AWS CLI configured
- kubectl installed
- Terraform >= 1.0

## Usage

### Option 1: GitHub Actions

#### 1. Update Variables
```hcl
enable_github_actions = true
github_repositories = [
  "repo:your-org/your-repo:*",
  "repo:your-org/another-repo:ref:refs/heads/main"
]
```

#### 2. Apply Terraform
```bash
terraform init
terraform apply
```

#### 3. Create GitHub Actions Workflow
Create `.github/workflows/deploy.yml`:
```yaml
name: Deploy to EKS

on:
  push:
    branches: [main]

permissions:
  id-token: write  # Required for OIDC
  contents: read

jobs:
  deploy:
    runs-on: ubuntu-latest
    steps:
      - name: Checkout code
        uses: actions/checkout@v4

      - name: Configure AWS credentials
        uses: aws-actions/configure-aws-credentials@v4
        with:
          role-to-assume: ${{ secrets.AWS_ROLE_ARN }}
          aws-region: us-east-1

      - name: Update kubeconfig
        run: aws eks update-kubeconfig --region us-east-1 --name demo-eks-cluster

      - name: Deploy to EKS
        run: |
          kubectl apply -f k8s/deployment.yaml
          kubectl rollout status deployment/my-app
```

#### 4. Add Secrets to GitHub
Add the role ARN as a repository secret:
```bash
# Get the role ARN
terraform output github_actions_role_arn

# Add to GitHub: Settings → Secrets → New repository secret
# Name: AWS_ROLE_ARN
# Value: (paste the ARN)
```

### Option 2: GitLab CI

#### 1. Get GitLab OIDC Thumbprint
```bash
# For GitLab.com
echo | openssl s_client -servername gitlab.com -showcerts -connect gitlab.com:443 2>&-  | openssl x509 -fingerprint -sha1 -noout -in /dev/stdin | cut -d'=' -f2 | tr -d ':'
```

#### 2. Update Variables
```hcl
enable_gitlab_ci = true
gitlab_url = "https://gitlab.com"
gitlab_thumbprints = ["<thumbprint-from-step-1>"]
gitlab_projects = [
  "project_path:your-group/your-project:*"
]
```

#### 3. Apply Terraform
```bash
terraform init
terraform apply
```

#### 4. Create GitLab CI Config
Create `.gitlab-ci.yml`:
```yaml
deploy:
  stage: deploy
  image:
    name: amazon/aws-cli:latest
    entrypoint: [""]
  id_tokens:
    GITLAB_OIDC_TOKEN:
      aud: https://gitlab.com
  before_script:
    - apk add --no-cache curl
    - curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
    - chmod +x kubectl && mv kubectl /usr/local/bin/
    - >
      export $(printf "AWS_ACCESS_KEY_ID=%s AWS_SECRET_ACCESS_KEY=%s AWS_SESSION_TOKEN=%s"
      $(aws sts assume-role-with-web-identity
      --role-arn ${ROLE_ARN}
      --role-session-name "gitlab-${CI_PROJECT_ID}-${CI_PIPELINE_ID}"
      --web-identity-token ${GITLAB_OIDC_TOKEN}
      --duration-seconds 3600
      --query 'Credentials.[AccessKeyId,SecretAccessKey,SessionToken]'
      --output text))
    - aws eks update-kubeconfig --region us-east-1 --name demo-eks-cluster
  script:
    - kubectl apply -f k8s/deployment.yaml
    - kubectl rollout status deployment/my-app
  only:
    - main
  variables:
    ROLE_ARN: "arn:aws:iam::123456789012:role/demo-eks-cluster-gitlab-ci-role"
```

### Option 3: Traditional CI/CD (Jenkins)

#### 1. Update Variables
```hcl
enable_traditional_ci = true
ci_principal_arns = [
  "arn:aws:iam::123456789012:user/jenkins-user"
]
ci_allowed_ips = [
  "1.2.3.4/32"  # Your Jenkins server IP
]
```

#### 2. Apply Terraform
```bash
terraform init
terraform apply
```

#### 3. Create Jenkins Pipeline
```groovy
pipeline {
    agent any

    environment {
        AWS_REGION = 'us-east-1'
        CLUSTER_NAME = 'demo-eks-cluster'
        ROLE_ARN = credentials('eks-role-arn')
        EXTERNAL_ID = 'eks-ci-external-id'
    }

    stages {
        stage('Assume Role') {
            steps {
                script {
                    def credentials = sh(
                        script: """
                            aws sts assume-role \
                                --role-arn ${ROLE_ARN} \
                                --role-session-name jenkins-${BUILD_NUMBER} \
                                --external-id ${EXTERNAL_ID} \
                                --query 'Credentials.[AccessKeyId,SecretAccessKey,SessionToken]' \
                                --output text
                        """,
                        returnStdout: true
                    ).trim().split()

                    env.AWS_ACCESS_KEY_ID = credentials[0]
                    env.AWS_SECRET_ACCESS_KEY = credentials[1]
                    env.AWS_SESSION_TOKEN = credentials[2]
                }
            }
        }

        stage('Deploy to EKS') {
            steps {
                sh '''
                    aws eks update-kubeconfig --region ${AWS_REGION} --name ${CLUSTER_NAME}
                    kubectl apply -f k8s/deployment.yaml
                    kubectl rollout status deployment/my-app
                '''
            }
        }
    }
}
```

## Security Best Practices

### 1. Use OIDC for Modern CI/CD
```hcl
# ✅ Good: No long-lived credentials
resource "aws_iam_openid_connect_provider" "github_actions" {
  url = "https://token.actions.githubusercontent.com"
  # ... OIDC configuration
}
```

### 2. Restrict Repository/Project Access
```hcl
# ✅ Good: Specific repository
"repo:your-org/your-repo:ref:refs/heads/main"

# ❌ Bad: All repositories
"repo:your-org/*:*"
```

### 3. Use External IDs
```hcl
Condition = {
  StringEquals = {
    "sts:ExternalId" = "unique-external-id"
  }
}
```

### 4. Limit IP Addresses
```hcl
Condition = {
  IpAddress = {
    "aws:SourceIp" = ["1.2.3.4/32"]
  }
}
```

### 5. Set Session Duration
```hcl
max_session_duration = 3600  # 1 hour
```

### 6. Use Namespace-Scoped Access
```hcl
access_scope {
  type       = "namespace"
  namespaces = ["production"]  # Only production namespace
}
```

## Available Access Policies

### AmazonEKSClusterAdminPolicy
- Full administrative access to the cluster
- Can create, read, update, delete all resources
- Equivalent to `cluster-admin` ClusterRole

### AmazonEKSAdminPolicy
- Administrative access with some restrictions
- Cannot modify cluster-scoped resources
- Good for application deployments

### AmazonEKSEditPolicy
- Can edit most resources
- Cannot modify roles or bindings
- Suitable for developers

## Comparison: OIDC vs Traditional Authentication

| Feature | OIDC (GitHub/GitLab) | Traditional (Jenkins) |
|---------|---------------------|----------------------|
| **Credentials** | Temporary tokens | Long-lived keys |
| **Setup Complexity** | Medium | Low |
| **Security** | High | Medium |
| **Key Rotation** | Automatic | Manual |
| **Audit Trail** | Excellent | Good |
| **Cost** | Free | Free |
| **Best For** | Modern CI/CD | Legacy systems |

## Troubleshooting

### GitHub Actions: "Error: Could not assume role"
**Solution:** Check the trust relationship and repository name:
```bash
aws iam get-role --role-name demo-eks-cluster-github-actions-role \
  --query 'Role.AssumeRolePolicyDocument'
```

### GitLab CI: "An error occurred (InvalidIdentityToken)"
**Solution:** Verify OIDC thumbprint:
```bash
aws iam list-open-id-connect-providers
aws iam get-open-id-connect-provider --open-id-connect-provider-arn <arn>
```

### Jenkins: "Access Denied"
**Solution:** Verify IP allowlist and external ID:
```bash
aws sts assume-role \
  --role-arn <role-arn> \
  --role-session-name test \
  --external-id eks-ci-external-id
```

## Testing Deployments

### Create a Test Deployment
Create `k8s/deployment.yaml`:
```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: my-app
  labels:
    app: my-app
spec:
  replicas: 2
  selector:
    matchLabels:
      app: my-app
  template:
    metadata:
      labels:
        app: my-app
    spec:
      containers:
      - name: nginx
        image: nginx:latest
        ports:
        - containerPort: 80
```

### Verify Deployment
```bash
kubectl get deployments
kubectl get pods
kubectl rollout status deployment/my-app
```

## Cleanup
```bash
terraform destroy
```

## Next Steps
- Proceed to Scenario 4 for IRSA (IAM Roles for Service Accounts)
- Implement secret management with AWS Secrets Manager
- Set up monitoring and alerting for deployments
- Configure blue-green or canary deployments
