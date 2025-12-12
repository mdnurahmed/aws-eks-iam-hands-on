output "developer_role_arn" {
  description = "ARN of the developer IAM role"
  value       = aws_iam_role.developer.arn
}

output "developer_role_name" {
  description = "Name of the developer IAM role"
  value       = aws_iam_role.developer.name
}

output "developer_user_arn" {
  description = "ARN of the developer IAM user (if created)"
  value       = var.create_iam_user ? aws_iam_user.developer[0].arn : null
}

output "developer_user_name" {
  description = "Name of the developer IAM user (if created)"
  value       = var.create_iam_user ? aws_iam_user.developer[0].name : null
}

output "developer_access_key_id" {
  description = "Access key ID for developer user (if created)"
  value       = var.create_iam_user && var.create_access_key ? aws_iam_access_key.developer[0].id : null
  sensitive   = true
}

output "developer_secret_access_key" {
  description = "Secret access key for developer user (if created)"
  value       = var.create_iam_user && var.create_access_key ? aws_iam_access_key.developer[0].secret : null
  sensitive   = true
}

output "assume_developer_role_command" {
  description = "Command to assume the developer role"
  value       = "aws sts assume-role --role-arn ${aws_iam_role.developer.arn} --role-session-name developer-session --external-id ${var.external_id}"
}

output "configure_kubectl_command" {
  description = "Command to configure kubectl for the cluster"
  value       = "aws eks update-kubeconfig --region ${var.aws_region} --name ${var.cluster_name}"
}

output "test_access_commands" {
  description = "Commands to test read-only access"
  value = {
    list_pods       = "kubectl get pods -A"
    list_nodes      = "kubectl get nodes"
    list_services   = "kubectl get svc -A"
    try_create_pod  = "kubectl run test-pod --image=nginx  # This should fail with permission denied"
    try_delete_pod  = "kubectl delete pod <pod-name>  # This should fail with permission denied"
  }
}

output "access_entry_status" {
  description = "Status of the developer access entry"
  value = {
    principal_arn = aws_eks_access_entry.developer.principal_arn
    type          = aws_eks_access_entry.developer.type
    created_at    = aws_eks_access_entry.developer.created_at
  }
}

output "access_policy_details" {
  description = "Details of the access policy association"
  value = {
    policy_arn   = aws_eks_access_policy_association.developer_view.policy_arn
    access_scope = aws_eks_access_policy_association.developer_view.access_scope
  }
}
