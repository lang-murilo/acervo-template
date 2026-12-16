# Etapa 8: o relatório diário em Lambda, agendado no EventBridge Scheduler.

data "archive_file" "relatorio" {
  type        = "zip"
  source_file = "${path.module}/../../etapa-08/relatorio.py"
  output_path = "${path.module}/relatorio.zip"
}

resource "aws_iam_role" "relatorio" {
  name = "acervo-relatorio"
  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Effect = "Allow", Principal = { Service = "lambda.amazonaws.com" }, Action = "sts:AssumeRole" }]
  })
}

resource "aws_iam_role_policy_attachment" "relatorio_logs" {
  role       = aws_iam_role.relatorio.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_iam_role_policy" "relatorio_s3" {
  name = "gravar-relatorios"
  role = aws_iam_role.relatorio.id
  policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Effect = "Allow", Action = "s3:PutObject", Resource = "${aws_s3_bucket.capas.arn}/relatorios/*" }]
  })
}

resource "aws_lambda_function" "relatorio" {
  function_name    = "acervo-relatorio"
  role             = aws_iam_role.relatorio.arn
  runtime          = "python3.12"
  architectures    = ["arm64"]
  handler          = "relatorio.lambda_handler"
  filename         = data.archive_file.relatorio.output_path
  source_code_hash = data.archive_file.relatorio.output_base64sha256
  timeout          = 15
  memory_size      = 128

  environment {
    variables = {
      ACERVO_URL = "http://${aws_lb.acervo.dns_name}"
      BUCKET     = aws_s3_bucket.capas.bucket
    }
  }
}

resource "aws_iam_role" "agendador" {
  name = "acervo-agendador"
  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Effect = "Allow", Principal = { Service = "scheduler.amazonaws.com" }, Action = "sts:AssumeRole" }]
  })
}

resource "aws_iam_role_policy" "agendador" {
  name = "chamar-relatorio"
  role = aws_iam_role.agendador.id
  policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Effect = "Allow", Action = "lambda:InvokeFunction", Resource = aws_lambda_function.relatorio.arn }]
  })
}

resource "aws_scheduler_schedule" "relatorio" {
  name                         = "acervo-relatorio"
  schedule_expression          = var.agenda_relatorio
  schedule_expression_timezone = "America/Sao_Paulo"

  flexible_time_window {
    mode = "OFF"
  }

  target {
    arn      = aws_lambda_function.relatorio.arn
    role_arn = aws_iam_role.agendador.arn
    input    = jsonencode({ origem = "agendado" })
  }
}
