# Projeto final do Acervo: a arquitetura da etapa 11, inteira em código.
# Rede, segurança, capas no S3, RDS, app no ECS Fargate atrás do ALB, relatório em Lambda
# agendado no EventBridge, e observabilidade com alarme e dashboard.

terraform {
  required_version = ">= 1.5"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.4"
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
data "aws_region" "atual" {}

variable "imagem" {
  description = "Imagem do container do Acervo (ECR da sua conta ou a pública do curso)."
  type        = string
  default     = "ghcr.io/lang-murilo/acervo:latest"
}

variable "email_alerta" {
  description = "E-mail que recebe os alarmes. Vazio = sem assinatura."
  type        = string
  default     = ""
}

variable "agenda_relatorio" {
  description = "Quando o relatório roda (EventBridge Scheduler)."
  type        = string
  default     = "cron(0 6 * * ? *)"
}

variable "tarefas" {
  description = "Quantidade de tarefas do Acervo no ECS."
  type        = number
  default     = 1
}

variable "raiz_repo" {
  description = "Caminho da raiz do repositório (onde ficam capas/ e labs/). Vazio = descobre sozinho."
  type        = string
  default     = ""
}

locals {
  # Acha a raiz do repositório (a pasta que tem capas/): funciona em projeto-final/terraform,
  # em terraform/ na raiz, ou numa pasta labs/etapa-NN/terraform.
  raiz = var.raiz_repo != "" ? var.raiz_repo : (
    fileexists("${path.module}/../capas/01.svg") ? "${path.module}/.." : (
      fileexists("${path.module}/../../capas/01.svg") ? "${path.module}/../.." : "${path.module}/../../.."
    )
  )
  capas_dir    = "${local.raiz}/capas"
  relatorio_py = "${local.raiz}/labs/etapa-08/relatorio.py"
}