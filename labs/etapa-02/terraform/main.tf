# Acervo - o mesmo ambiente do acervo-base.yaml, agora em Terraform (lab da etapa 2).

terraform {
  required_version = ">= 1.5"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"

  default_tags {
    tags = {
      Projeto    = "acervo"
      Gerenciado = "terraform"
    }
  }
}

variable "versionamento" {
  description = "Versionamento do bucket das capas: Disabled (padrao, so na criacao) ou Enabled."
  type        = string
  default     = "Disabled"

  validation {
    condition     = contains(["Disabled", "Enabled"], var.versionamento)
    error_message = "Use Disabled ou Enabled."
  }
}

data "aws_caller_identity" "atual" {}

resource "aws_s3_bucket" "capas" {
  bucket = "acervo-capas-${data.aws_caller_identity.atual.account_id}"
}

resource "aws_s3_bucket_public_access_block" "capas" {
  bucket                  = aws_s3_bucket.capas.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "capas" {
  bucket = aws_s3_bucket.capas.id
  versioning_configuration {
    status = var.versionamento
  }
}

resource "aws_iam_role" "app" {
  name = "acervo-app"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy" "ler_capas" {
  name = "ler-capas"
  role = aws_iam_role.app.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "ListarCapas"
        Effect   = "Allow"
        Action   = "s3:ListBucket"
        Resource = aws_s3_bucket.capas.arn
      },
      {
        Sid      = "LerCapas"
        Effect   = "Allow"
        Action   = "s3:GetObject"
        Resource = "${aws_s3_bucket.capas.arn}/*"
      }
    ]
  })
}

output "bucket_capas" {
  value = aws_s3_bucket.capas.bucket
}

output "role_app_arn" {
  value = aws_iam_role.app.arn
}
