output "github_actions_role_arn" {
  description = "Add this as a GitHub secret named AWS_ROLE_ARN"
  value       = aws_iam_role.github_actions.arn
}

output "oidc_provider_arn" {
  description = "GitHub Actions OIDC provider ARN"
  value       = aws_iam_openid_connect_provider.github_actions.arn
}

output "next_steps" {
  value = <<-EOT
    1. Copy the role ARN above
    2. Go to GitHub repo Settings -> Secrets and variables -> Actions
    3. Create secret: AWS_ROLE_ARN = ${aws_iam_role.github_actions.arn}
    4. Create secret: GITOPS_PAT = <your GitHub PAT with repo scope>
    5. Push code to main branch to trigger the CI workflow
  EOT
}
