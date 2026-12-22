# Missão da etapa 2: versionar em Terraform o orçamento da etapa 1.
# Complete os trechos marcados com TODO. Recurso: aws_budgets_budget.

variable "email_alerta" {
  description = "E-mail que recebe os alertas do orçamento."
  type        = string
}

resource "aws_budgets_budget" "mensal" {
  name         = "acervo-mensal"
  budget_type  = "COST"
  time_unit    = "MONTHLY"
  limit_amount = "5"
  limit_unit   = "USD"

  # TODO: um alerta de gasto real (ACTUAL) em 80%.
  # TODO: um alerta de gasto previsto (FORECASTED) em 100%.
  # Os dois mandam e-mail para var.email_alerta (bloco notification).
}
