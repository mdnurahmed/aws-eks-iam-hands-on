output "github_actions_role_arn" {
  description = "ARN of the GitHub Actions IAM role"
  value       = var.enable_github_actions ? aws_iam_role.github_actions_eks[0].arn : null
}

output "github_actions_role_name" {
  description = "Name of the GitHub Actions IAM role"
  value       = var.enable_github_actions ? aws_iam_role.github_actions_eks[0].name : null
}

output "github_oidc_provider_arn" {
  description = "ARN of the GitHub Actions OIDC provider"
  value       = var.enable_github_actions ? aws_iam_openid_connect_provider.github_actions[0].arn : null
}

output "gitlab_ci_role_arn" {
  description = "ARN of the GitLab CI IAM role"
  value       = var.enable_gitlab_ci ? aws_iam_role.gitlab_ci_eks[0].arn : null
}

output "gitlab_ci_role_name" {
  description = "Name of the GitLab CI IAM role"
  value       = var.enable_gitlab_ci ? aws_iam_role.gitlab_ci_eks[0].name : null
}

output "gitlab_oidc_provider_arn" {
  description = "ARN of the GitLab CI OIDC provider"
  value       = var.enable_gitlab_ci ? aws_iam_openid_connect_provider.gitlab_ci[0].arn : null
}

output "traditional_ci_role_arn" {
  description = "ARN of the traditional CI/CD IAM role"
  value       = var.enable_traditional_ci ? aws_iam_role.traditional_ci_eks[0].arn : null
}

output "traditional_ci_role_name" {
  description = "Name of the traditional CI/CD IAM role"
  value       = var.enable_traditional_ci ? aws_iam_role.traditional_ci_eks[0].name : null
}

output "eks_ci_policy_arn" {
  description = "ARN of the EKS CI/CD policy"
  value       = aws_iam_policy.eks_ci_policy.arn
}

output "github_actions_workflow_example" {
  description = "Example GitHub Actions workflow configuration"
  value = var.enable_github_actions ? <<-EOT
    name: Deploy to EKS

    on:
      push:
        branches: [main]

    permissions:
      id-token: write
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
              role-to-assume: ${aws_iam_role.github_actions_eks[0].arn}
              aws-region: ${var.aws_region}

          - name: Update kubeconfig
            run: |
              aws eks update-kubeconfig --region ${var.aws_region} --name ${var.cluster_name}

          - name: Deploy to EKS
            run: |
              kubectl apply -f k8s/
              kubectl rollout status deployment/my-app
  EOT
  : null
}

output "gitlab_ci_config_example" {
  description = "Example GitLab CI configuration"
  value = var.enable_gitlab_ci ? <<-EOT
    deploy:
      stage: deploy
      image:
        name: amazon/aws-cli:latest
        entrypoint: [""]
      id_tokens:
        GITLAB_OIDC_TOKEN:
          aud: ${var.gitlab_url}
      before_script:
        - >
          export $(printf "AWS_ACCESS_KEY_ID=%s AWS_SECRET_ACCESS_KEY=%s AWS_SESSION_TOKEN=%s"
          $(aws sts assume-role-with-web-identity
          --role-arn ${aws_iam_role.gitlab_ci_eks[0].arn}
          --role-session-name "gitlab-$${CI_PROJECT_ID}-$${CI_PIPELINE_ID}"
          --web-identity-token $${GITLAB_OIDC_TOKEN}
          --duration-seconds 3600
          --query 'Credentials.[AccessKeyId,SecretAccessKey,SessionToken]'
          --output text))
        - aws eks update-kubeconfig --region ${var.aws_region} --name ${var.cluster_name}
      script:
        - kubectl apply -f k8s/
        - kubectl rollout status deployment/my-app
      only:
        - main
  EOT
  : null
}

output "jenkins_pipeline_example" {
  description = "Example Jenkins pipeline configuration"
  value = var.enable_traditional_ci ? <<-EOT
    pipeline {
        agent any

        environment {
            AWS_REGION = '${var.aws_region}'
            CLUSTER_NAME = '${var.cluster_name}'
            ROLE_ARN = '${aws_iam_role.traditional_ci_eks[0].arn}'
            EXTERNAL_ID = '${var.ci_external_id}'
        }

        stages {
            stage('Assume Role') {
                steps {
                    script {
                        def credentials = sh(
                            script: """
                                aws sts assume-role \
                                    --role-arn $${ROLE_ARN} \
                                    --role-session-name jenkins-$${BUILD_NUMBER} \
                                    --external-id $${EXTERNAL_ID} \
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

            stage('Update kubeconfig') {
                steps {
                    sh 'aws eks update-kubeconfig --region $${AWS_REGION} --name $${CLUSTER_NAME}'
                }
            }

            stage('Deploy') {
                steps {
                    sh '''
                        kubectl apply -f k8s/
                        kubectl rollout status deployment/my-app
                    '''
                }
            }
        }
    }
  EOT
  : null
}

output "test_commands" {
  description = "Commands to test CI/CD access"
  value = {
    github_actions = var.enable_github_actions ? "Push to main branch in your repository to trigger the workflow" : "GitHub Actions not enabled"
    gitlab_ci      = var.enable_gitlab_ci ? "Push to main branch in your GitLab project to trigger the pipeline" : "GitLab CI not enabled"
    traditional_ci = var.enable_traditional_ci ? "aws sts assume-role --role-arn ${try(aws_iam_role.traditional_ci_eks[0].arn, "")} --role-session-name test --external-id ${var.ci_external_id}" : "Traditional CI not enabled"
  }
}
