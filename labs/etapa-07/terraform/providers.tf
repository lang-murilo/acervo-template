# O Acervo inteiro, das etapas 3 a 6, em código: rede, security groups, roles, capas no S3,
# banco no RDS e o app em EC2 atrás do ALB. Mais a preparação para o ECS (etapa 7).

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

data "aws_caller_identity" "atual" {}
