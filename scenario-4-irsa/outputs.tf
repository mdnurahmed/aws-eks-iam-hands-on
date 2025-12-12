output "oidc_provider_arn" {
  description = "ARN of the OIDC provider"
  value       = aws_iam_openid_connect_provider.cluster.arn
}

output "oidc_provider_url" {
  description = "URL of the OIDC provider"
  value       = local.oidc_provider_url
}

output "s3_bucket_name" {
  description = "Name of the S3 bucket"
  value       = aws_s3_bucket.app_data.id
}

output "s3_bucket_arn" {
  description = "ARN of the S3 bucket"
  value       = aws_s3_bucket.app_data.arn
}

output "s3_role_arn" {
  description = "ARN of the IAM role for S3 access"
  value       = aws_iam_role.s3_access.arn
}

output "dynamodb_table_name" {
  description = "Name of the DynamoDB table"
  value       = aws_dynamodb_table.app_data.name
}

output "dynamodb_table_arn" {
  description = "ARN of the DynamoDB table"
  value       = aws_dynamodb_table.app_data.arn
}

output "dynamodb_role_arn" {
  description = "ARN of the IAM role for DynamoDB access"
  value       = aws_iam_role.dynamodb_access.arn
}

output "secrets_manager_secret_arn" {
  description = "ARN of the Secrets Manager secret"
  value       = aws_secretsmanager_secret.app_config.arn
}

output "secrets_role_arn" {
  description = "ARN of the IAM role for Secrets Manager access"
  value       = aws_iam_role.secrets_access.arn
}

output "namespace" {
  description = "Kubernetes namespace"
  value       = kubernetes_namespace.app.metadata[0].name
}

output "service_accounts" {
  description = "Kubernetes service accounts"
  value = {
    s3_access       = kubernetes_service_account.s3_access.metadata[0].name
    dynamodb_access = kubernetes_service_account.dynamodb_access.metadata[0].name
    secrets_access  = kubernetes_service_account.secrets_access.metadata[0].name
  }
}

output "test_pod_s3" {
  description = "Example pod manifest for testing S3 access"
  value = <<-EOT
    apiVersion: v1
    kind: Pod
    metadata:
      name: s3-test-pod
      namespace: ${kubernetes_namespace.app.metadata[0].name}
    spec:
      serviceAccountName: ${kubernetes_service_account.s3_access.metadata[0].name}
      containers:
      - name: aws-cli
        image: amazon/aws-cli:latest
        command:
          - sleep
          - "3600"
        env:
        - name: BUCKET_NAME
          value: "${aws_s3_bucket.app_data.id}"
  EOT
}

output "test_pod_dynamodb" {
  description = "Example pod manifest for testing DynamoDB access"
  value = <<-EOT
    apiVersion: v1
    kind: Pod
    metadata:
      name: dynamodb-test-pod
      namespace: ${kubernetes_namespace.app.metadata[0].name}
    spec:
      serviceAccountName: ${kubernetes_service_account.dynamodb_access.metadata[0].name}
      containers:
      - name: aws-cli
        image: amazon/aws-cli:latest
        command:
          - sleep
          - "3600"
        env:
        - name: TABLE_NAME
          value: "${aws_dynamodb_table.app_data.name}"
  EOT
}

output "test_pod_secrets" {
  description = "Example pod manifest for testing Secrets Manager access"
  value = <<-EOT
    apiVersion: v1
    kind: Pod
    metadata:
      name: secrets-test-pod
      namespace: ${kubernetes_namespace.app.metadata[0].name}
    spec:
      serviceAccountName: ${kubernetes_service_account.secrets_access.metadata[0].name}
      containers:
      - name: aws-cli
        image: amazon/aws-cli:latest
        command:
          - sleep
          - "3600"
        env:
        - name: SECRET_ARN
          value: "${aws_secretsmanager_secret.app_config.arn}"
  EOT
}

output "test_commands" {
  description = "Commands to test IRSA functionality"
  value = {
    s3_test = <<-EOT
      # Create the test pod
      kubectl apply -f - <<EOF
      $(terraform output -raw test_pod_s3)
      EOF

      # Wait for pod to be ready
      kubectl wait --for=condition=ready pod/s3-test-pod -n ${kubernetes_namespace.app.metadata[0].name}

      # Test S3 access
      kubectl exec -it s3-test-pod -n ${kubernetes_namespace.app.metadata[0].name} -- aws s3 ls s3://${aws_s3_bucket.app_data.id}/
      kubectl exec -it s3-test-pod -n ${kubernetes_namespace.app.metadata[0].name} -- aws s3 cp /etc/hostname s3://${aws_s3_bucket.app_data.id}/test-file.txt
      kubectl exec -it s3-test-pod -n ${kubernetes_namespace.app.metadata[0].name} -- aws s3 ls s3://${aws_s3_bucket.app_data.id}/
    EOT

    dynamodb_test = <<-EOT
      # Create the test pod
      kubectl apply -f - <<EOF
      $(terraform output -raw test_pod_dynamodb)
      EOF

      # Wait for pod to be ready
      kubectl wait --for=condition=ready pod/dynamodb-test-pod -n ${kubernetes_namespace.app.metadata[0].name}

      # Test DynamoDB access
      kubectl exec -it dynamodb-test-pod -n ${kubernetes_namespace.app.metadata[0].name} -- aws dynamodb put-item --table-name ${aws_dynamodb_table.app_data.name} --item '{"id":{"S":"test-id"},"data":{"S":"test-data"}}'
      kubectl exec -it dynamodb-test-pod -n ${kubernetes_namespace.app.metadata[0].name} -- aws dynamodb get-item --table-name ${aws_dynamodb_table.app_data.name} --key '{"id":{"S":"test-id"}}'
    EOT

    secrets_test = <<-EOT
      # Create the test pod
      kubectl apply -f - <<EOF
      $(terraform output -raw test_pod_secrets)
      EOF

      # Wait for pod to be ready
      kubectl wait --for=condition=ready pod/secrets-test-pod -n ${kubernetes_namespace.app.metadata[0].name}

      # Test Secrets Manager access
      kubectl exec -it secrets-test-pod -n ${kubernetes_namespace.app.metadata[0].name} -- aws secretsmanager get-secret-value --secret-id ${aws_secretsmanager_secret.app_config.name}
    EOT
  }
}
