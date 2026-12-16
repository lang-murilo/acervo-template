# Etapa 9: alarme de erro 5xx com aviso por e-mail, e um dashboard.

resource "aws_sns_topic" "alertas" {
  name = "acervo-alertas"
}

resource "aws_sns_topic_subscription" "email" {
  count     = var.email_alerta == "" ? 0 : 1
  topic_arn = aws_sns_topic.alertas.arn
  protocol  = "email"
  endpoint  = var.email_alerta
}

locals {
  dimensoes_alb = {
    LoadBalancer = aws_lb.acervo.arn_suffix
    TargetGroup  = aws_lb_target_group.acervo.arn_suffix
  }
}

resource "aws_cloudwatch_metric_alarm" "erros_5xx" {
  alarm_name          = "acervo-erros-5xx"
  alarm_description   = "O Acervo respondeu 5 ou mais erros 5xx em 1 minuto. Runbook: runbook/erros-5xx.md"
  namespace           = "AWS/ApplicationELB"
  metric_name         = "HTTPCode_Target_5XX_Count"
  dimensions          = local.dimensoes_alb
  statistic           = "Sum"
  period              = 60
  evaluation_periods  = 1
  threshold           = 5
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alertas.arn]
  ok_actions          = [aws_sns_topic.alertas.arn]
}

resource "aws_cloudwatch_metric_alarm" "sem_alvos" {
  alarm_name          = "acervo-sem-alvos-saudaveis"
  alarm_description   = "Nenhuma tarefa saudavel no target group: o site esta fora do ar."
  namespace           = "AWS/ApplicationELB"
  metric_name         = "HealthyHostCount"
  dimensions          = local.dimensoes_alb
  statistic           = "Minimum"
  period              = 60
  evaluation_periods  = 2
  threshold           = 1
  comparison_operator = "LessThanThreshold"
  treat_missing_data  = "breaching"
  alarm_actions       = [aws_sns_topic.alertas.arn]
  ok_actions          = [aws_sns_topic.alertas.arn]
}

resource "aws_cloudwatch_dashboard" "acervo" {
  dashboard_name = "acervo"
  dashboard_body = jsonencode({
    widgets = [
      {
        type = "metric", x = 0, y = 0, width = 12, height = 6
        properties = {
          title  = "Pedidos e erros"
          region = data.aws_region.atual.region
          stat   = "Sum"
          period = 60
          metrics = [
            ["AWS/ApplicationELB", "RequestCount", "LoadBalancer", aws_lb.acervo.arn_suffix],
            [".", "HTTPCode_Target_5XX_Count", ".", ".", "TargetGroup", aws_lb_target_group.acervo.arn_suffix],
          ]
        }
      },
      {
        type = "metric", x = 12, y = 0, width = 12, height = 6
        properties = {
          title   = "Tempo de resposta (p90)"
          region  = data.aws_region.atual.region
          stat    = "p90"
          period  = 60
          metrics = [["AWS/ApplicationELB", "TargetResponseTime", "LoadBalancer", aws_lb.acervo.arn_suffix]]
        }
      },
      {
        type = "metric", x = 0, y = 6, width = 12, height = 6
        properties = {
          title  = "CPU e memória das tarefas"
          region = data.aws_region.atual.region
          stat   = "Average"
          period = 60
          metrics = [
            ["AWS/ECS", "CPUUtilization", "ClusterName", aws_ecs_cluster.acervo.name, "ServiceName", aws_ecs_service.acervo.name],
            [".", "MemoryUtilization", ".", ".", ".", "."],
          ]
        }
      },
      {
        type = "metric", x = 12, y = 6, width = 12, height = 6
        properties = {
          title   = "Conexões no banco"
          region  = data.aws_region.atual.region
          stat    = "Maximum"
          period  = 60
          metrics = [["AWS/RDS", "DatabaseConnections", "DBInstanceIdentifier", aws_db_instance.acervo.identifier]]
        }
      },
    ]
  })
}
