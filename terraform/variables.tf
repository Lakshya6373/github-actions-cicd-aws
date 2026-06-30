variable "aws_region" {
  type    = string
  default = "ap-south-1"
}

variable "github_org" {
  description = "GitHub username or organization"
  type        = string
  default     = "Lakshya6373"
}

variable "github_repo" {
  description = "GitHub repository name"
  type        = string
  default     = "github-actions-cicd-aws"
}

variable "ecr_repo_name" {
  type    = string
  default = "devops-lab"
}
