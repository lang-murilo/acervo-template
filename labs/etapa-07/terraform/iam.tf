# Etapas 1, 5 e 6: a role do app na EC2. Etapa 7: as duas roles do ECS.

locals {
  ler_capas = {
    Version = "2012-10-17"
    Statement = [
      { Sid = "ListarCapas", Effect = "Allow", Action = "s3:ListBucket", Resource = aws_s3_bucket.capas.arn },
      { Sid = "LerCapas", Effect = "Allow", Action = "s3:GetObject", Resource = "${aws_s3_bucket.capas.arn}/*" },
    ]
  }
  ler_senha = {
    Version = "2012-10-17"
    Statement = [{
      Sid      = "LerSenhaDoBanco"
      Effect   = "Allow"
      Action   = "secretsmanager:GetSecretValue"
      Resource = aws_db_instance.acervo.master_user_secret[0].secret_arn
    }]
  }
}

# --- EC2 ---

resource "aws_iam_role" "app" {
  name = "acervo-app"
  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Effect = "Allow", Principal = { Service = "ec2.amazonaws.com" }, Action = "sts:AssumeRole" }]
  })
}

resource "aws_iam_role_policy_attachment" "app_ssm" {
  role       = aws_iam_role.app.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy" "app_capas" {
  name   = "ler-capas"
  role   = aws_iam_role.app.id
  policy = jsonencode(local.ler_capas)
}

resource "aws_iam_role_policy" "app_senha" {
  name   = "ler-senha-banco"
  role   = aws_iam_role.app.id
  policy = jsonencode(local.ler_senha)
}

resource "aws_iam_instance_profile" "app" {
  name = "acervo-app"
  role = aws_iam_role.app.name
}

# --- ECS ---

# Execução: quem o ECS usa para baixar a imagem, mandar log e injetar a senha no container.
resource "aws_iam_role" "execucao" {
  name = "acervo-execucao"
  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Effect = "Allow", Principal = { Service = "ecs-tasks.amazonaws.com" }, Action = "sts:AssumeRole" }]
  })
}

resource "aws_iam_role_policy_attachment" "execucao" {
  role       = aws_iam_role.execucao.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_iam_role_policy" "execucao_senha" {
  name   = "ler-senha-banco"
  role   = aws_iam_role.execucao.id
  policy = jsonencode(local.ler_senha)
}

# Tarefa: o que o app, dentro do container, pode fazer. Aqui, só ler as capas.
resource "aws_iam_role" "tarefa" {
  name = "acervo-tarefa"
  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Effect = "Allow", Principal = { Service = "ecs-tasks.amazonaws.com" }, Action = "sts:AssumeRole" }]
  })
}

resource "aws_iam_role_policy" "tarefa_capas" {
  name   = "ler-capas"
  role   = aws_iam_role.tarefa.id
  policy = jsonencode(local.ler_capas)
}
