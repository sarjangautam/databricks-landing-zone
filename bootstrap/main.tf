terraform {
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 5.0" }
  }
}

provider "aws" {
  region = var.region
}

variable "region" {
  type    = string
  default = "ap-southeast-2"
}

variable "state_bucket_name" {
  type = string # must be globally unique, e.g. tfstate-yourname-dbx-lab
}

variable "github_repo" {
  type = string # format: yourGitHubUser/databricks-landing-zone
}

# 1. The bucket that will hold all Terraform state files
resource "aws_s3_bucket" "state" {
  bucket        = var.state_bucket_name
  force_destroy = true # lets "terraform destroy" delete the bucket even if it contains files
}

# 2. Versioning keeps old state versions so you can recover from mistakes
resource "aws_s3_bucket_versioning" "state" {
  bucket = aws_s3_bucket.state.id
  versioning_configuration {
    status = "Enabled"
  }
}

# 3. Block any public access
resource "aws_s3_bucket_public_access_block" "state" {
  bucket                  = aws_s3_bucket.state.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# 4. Tell AWS to trust identity tokens issued by GitHub Actions
resource "aws_iam_openid_connect_provider" "github" {
  url             = "https://token.actions.githubusercontent.com"
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = ["6938fd4d98bab03faadb97b34396831e3780aea1"] # AWS now largely ignores this for GitHub, but older provider versions require it
}

# 5. Trust policy: only workflows from YOUR repo may assume the role
data "aws_iam_policy_document" "trust" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }
    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["repo:${var.github_repo}:*"]
    }
  }
}

resource "aws_iam_role" "github" {
  name               = "github-terraform-databricks-lab"
  assume_role_policy = data.aws_iam_policy_document.trust.json
}

# 6. Permissions: the role can only read/write the state bucket, nothing else
data "aws_iam_policy_document" "state_access" {
  statement {
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.state.arn]
  }
  statement {
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["${aws_s3_bucket.state.arn}/*"]
  }
}

resource "aws_iam_role_policy" "state_access" {
  name   = "state-bucket-access"
  role   = aws_iam_role.github.id
  policy = data.aws_iam_policy_document.state_access.json
}

output "role_arn" {
  value = aws_iam_role.github.arn
}