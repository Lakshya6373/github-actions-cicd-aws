# GitHub Actions CI/CD with AWS ECR and EKS

A complete CI/CD pipeline using GitHub Actions that builds, tests, scans, pushes
container images to AWS ECR, and triggers deployment to EKS via GitOps.

---

## Table of Contents

- [Overview](#overview)
- [Architecture](#architecture)
- [What You Will Learn](#what-you-will-learn)
- [Prerequisites](#prerequisites)
- [Quick Start](#quick-start)
- [Project Structure](#project-structure)
- [Workflow Breakdown](#workflow-breakdown)
- [OIDC Authentication](#oidc-authentication)
- [Reusable Workflows](#reusable-workflows)
- [Branch Strategy](#branch-strategy)
- [Cost Estimate](#cost-estimate)
- [Destroy Everything](#destroy-everything)
- [Troubleshooting](#troubleshooting)
- [References](#references)

---

## Overview

This project demonstrates industry-standard GitHub Actions CI/CD with:

- OIDC-based AWS authentication (no stored access keys)
- Multi-stage Docker builds with layer caching
- Trivy vulnerability scanning with SARIF upload to GitHub Security
- Semantic image tagging (commit SHA + branch + latest)
- GitOps trigger (updates image tag in ArgoCD repo)
- Reusable workflow patterns for DRY pipeline code
- Matrix strategy for multi-environment deployment
- Branch protection rules and environment approvals

---

## Architecture

```
GitHub Repository (this project)
│
├── Push to main / PR created
│   └── Triggers: .github/workflows/ci.yaml
│
├── CI Workflow Steps:
│   ├── Lint + Unit Test
│   ├── Build Docker Image (multi-stage, cached)
│   ├── Trivy Scan (SARIF -> GitHub Security tab)
│   ├── OIDC -> Assume AWS Role (no keys stored)
│   ├── Push to ECR (tagged: sha-abc123, latest)
│   └── Trigger CD Workflow
│
├── CD Workflow (.github/workflows/cd.yaml):
│   ├── Clone GitOps repo (argocd-gitops)
│   ├── Update image tag in overlays/<env>/kustomization.yaml
│   ├── Commit and push
│   └── ArgoCD detects change -> deploys
│
└── AWS Resources (Terraform):
    ├── IAM OIDC Identity Provider for GitHub Actions
    ├── IAM Role (scoped to this repo only)
    └── ECR Repository
```

---

## What You Will Learn

- GitHub Actions workflow syntax and best practices
- OIDC federation with AWS (keyless authentication)
- Docker build caching strategies in CI
- Container vulnerability scanning in CI pipelines
- GitOps-triggered deployments (CI does NOT deploy directly)
- Reusable workflows and composite actions
- Matrix builds for multi-environment promotion
- GitHub Environments for deployment approvals

---

## Prerequisites

- **terraform-aws-foundation** applied (ECR repository exists)
- GitHub repository created for this project
- AWS CLI configured locally (for Terraform)

---

## Quick Start

```bash
cd github-actions-cicd-aws

# 1. Deploy AWS resources (OIDC provider + IAM role)
cd terraform
terraform init
terraform plan -var="github_org=Lakshya6373" -var="github_repo=github-actions-cicd-aws"
terraform apply -auto-approve

# 2. Copy the role ARN from output
terraform output github_actions_role_arn

# 3. Add the role ARN as a GitHub repo secret:
#    Settings -> Secrets -> Actions -> New secret
#    Name: AWS_ROLE_ARN
#    Value: <the ARN from step 2>

# 4. Push this project to GitHub — workflows will run on push
```

---

## Project Structure

```
github-actions-cicd-aws/
├── .github/
│   └── workflows/
│       ├── ci.yaml                 # Main CI pipeline (build, test, scan, push)
│       ├── cd.yaml                 # CD pipeline (update GitOps repo)
│       └── reusable-docker.yaml    # Reusable workflow for Docker build+push
├── terraform/
│   ├── main.tf                     # OIDC provider + IAM role for GitHub Actions
│   ├── variables.tf
│   ├── outputs.tf
│   ├── providers.tf
│   └── versions.tf
├── app/
│   ├── Dockerfile
│   ├── app.py
│   ├── requirements.txt
│   └── tests/
│       └── test_app.py
├── scripts/
│   └── destroy.sh
├── .gitignore
└── README.md
```

---

## Workflow Breakdown

### CI Workflow (ci.yaml)

Triggered on: push to main, pull requests

```
Jobs:
  lint-and-test:
    - Checkout code
    - Setup Python
    - Install dependencies
    - Run flake8 linting
    - Run pytest

  build-and-push:
    needs: lint-and-test
    - Checkout code
    - Configure AWS credentials (OIDC)
    - Login to ECR
    - Setup Docker Buildx
    - Build image (with cache from ECR)
    - Run Trivy scan
    - Push to ECR (if main branch)
    - Upload SARIF to GitHub Security

  trigger-deploy:
    needs: build-and-push
    if: github.ref == 'refs/heads/main'
    - Trigger CD workflow with image tag
```

### CD Workflow (cd.yaml)

Triggered by: workflow_dispatch from CI, or manual trigger

```
Jobs:
  deploy:
    environment: dev  (or staging/prod with approval gates)
    - Clone ArgoCD GitOps repo
    - Update image tag in kustomization.yaml
    - Commit and push
    - ArgoCD handles actual deployment
```

---

## OIDC Authentication

Traditional approach (insecure):
- Store AWS_ACCESS_KEY_ID and AWS_SECRET_ACCESS_KEY as GitHub secrets
- Keys are long-lived and have broad permissions
- If leaked, attacker has permanent access

OIDC approach (industry standard, used here):
- GitHub presents a signed JWT token to AWS
- AWS verifies the token came from your specific repo and branch
- AWS issues temporary credentials (15 min lifetime)
- No stored keys anywhere

Terraform creates:
- An IAM OIDC Identity Provider trusting `token.actions.githubusercontent.com`
- An IAM Role with a trust policy scoped to your specific repo

---

## Reusable Workflows

`reusable-docker.yaml` is a callable workflow that any repo can use:

```yaml
jobs:
  build:
    uses: Lakshya6373/github-actions-cicd-aws/.github/workflows/reusable-docker.yaml@main
    with:
      image_name: my-other-app
      dockerfile: ./Dockerfile
    secrets:
      aws_role_arn: ${{ secrets.AWS_ROLE_ARN }}
```

This is the DRY pattern teams use when 50+ repos need the same CI logic.

---

## Branch Strategy

| Branch | CI | CD Target | Approval |
|--------|-----|-----------|----------|
| feature/* | Lint + test only | None | None |
| main | Full CI + push to ECR | dev | Automatic |
| release/* | Full CI + push | staging | Manual (GitHub Environment) |
| tag v*.*.* | Full CI + push | prod | Manual + 2 reviewers |

---

## Cost Estimate

| Resource | Cost |
|----------|------|
| GitHub Actions | 2000 free minutes/month (public repos unlimited) |
| AWS OIDC Provider | Free |
| IAM Role | Free |
| ECR (under 500MB) | Free |

Total additional cost: $0 for learning.

---

## Destroy Everything

```bash
cd terraform
terraform destroy -auto-approve
```

This removes the OIDC provider and IAM role. Workflows will fail on next run (no credentials). ECR is managed by the foundation project.

---

## Troubleshooting

| Issue | Cause | Fix |
|-------|-------|-----|
| `Not authorized to perform sts:AssumeRoleWithWebIdentity` | OIDC trust policy mismatch | Verify repo name and branch in IAM role trust |
| `Error: Cannot pull from ECR` | Role missing ECR permissions | Check IAM policy has ecr:GetAuthorizationToken |
| Trivy scan timeout | Large image or slow network | Add `--timeout 10m` flag |
| CD workflow not triggering | Missing `workflow_dispatch` trigger | Verify cd.yaml has correct trigger |
| Git push fails in CD job | Token lacks write access | Use a PAT with `repo` scope or fine-grained token |

---

## References

- [GitHub Actions Documentation](https://docs.github.com/en/actions)
- [Configuring OIDC in AWS](https://docs.github.com/en/actions/deployment/security-hardening-your-deployments/configuring-openid-connect-in-amazon-web-services)
- [Docker Build Push Action](https://github.com/docker/build-push-action)
- [Trivy Action](https://github.com/aquasecurity/trivy-action)
- [Reusable Workflows](https://docs.github.com/en/actions/using-workflows/reusing-workflows)
