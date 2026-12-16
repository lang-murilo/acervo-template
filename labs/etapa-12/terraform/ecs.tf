# O Acervo em container: ALB nas públicas, tarefas Fargate nas privadas.

resource "aws_cloudwatch_log_group" "app" {
  name              = "/acervo/app"
  retention_in_days = 7
}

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
  name = "ler-senha-banco"
  role = aws_iam_role.execucao.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = "secretsmanager:GetSecretValue"
      Resource = aws_db_instance.acervo.master_user_secret[0].secret_arn
    }]
  })
}

resource "aws_iam_role" "tarefa" {
  name = "acervo-tarefa"
  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Effect = "Allow", Principal = { Service = "ecs-tasks.amazonaws.com" }, Action = "sts:AssumeRole" }]
  })
}

resource "aws_iam_role_policy" "tarefa_capas" {
  name = "ler-capas"
  role = aws_iam_role.tarefa.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      { Sid = "ListarCapas", Effect = "Allow", Action = "s3:ListBucket", Resource = aws_s3_bucket.capas.arn },
      { Sid = "LerCapas", Effect = "Allow", Action = "s3:GetObject", Resource = "${aws_s3_bucket.capas.arn}/*" },
    ]
  })
}

resource "aws_lb" "acervo" {
  name               = "acervo-alb"
  load_balancer_type = "application"
  internal           = false
  subnets            = [for s in aws_subnet.publica : s.id]
  security_groups    = [aws_security_group.alb.id]
}

resource "aws_lb_target_group" "acervo" {
  name                 = "acervo-ecs-tg"
  port                 = 8080
  protocol             = "HTTP"
  target_type          = "ip"
  vpc_id               = aws_vpc.acervo.id
  deregistration_delay = 30
  health_check {
    path                = "/health"
    interval            = 10
    healthy_threshold   = 2
    unhealthy_threshold = 2
  }
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.acervo.arn
  port              = 80
  protocol          = "HTTP"
  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.acervo.arn
  }
}

resource "aws_ecs_cluster" "acervo" {
  name = "acervo"
}

resource "aws_ecs_task_definition" "acervo" {
  family                   = "acervo"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = "256"
  memory                   = "512"
  execution_role_arn       = aws_iam_role.execucao.arn
  task_role_arn            = aws_iam_role.tarefa.arn

  container_definitions = jsonencode([{
    name         = "acervo"
    image        = var.imagem
    essential    = true
    portMappings = [{ containerPort = 8080, protocol = "tcp" }]
    environment = [
      { name = "ACERVO_SSM", value = "0" },
      { name = "ACERVO_PORTA", value = "8080" },
      { name = "AWS_REGION", value = data.aws_region.atual.region },
      { name = "ACERVO_BUCKET", value = aws_s3_bucket.capas.bucket },
      { name = "ACERVO_DB_HOST", value = aws_db_instance.acervo.address },
    ]
    secrets = [
      { name = "ACERVO_DB_USUARIO", valueFrom = "${aws_db_instance.acervo.master_user_secret[0].secret_arn}:username::" },
      { name = "ACERVO_DB_SENHA", valueFrom = "${aws_db_instance.acervo.master_user_secret[0].secret_arn}:password::" },
    ]
    logConfiguration = {
      logDriver = "awslogs"
      options = {
        awslogs-group         = aws_cloudwatch_log_group.app.name
        awslogs-region        = data.aws_region.atual.region
        awslogs-stream-prefix = "acervo"
      }
    }
  }])
}

resource "aws_ecs_service" "acervo" {
  name                              = "acervo"
  cluster                           = aws_ecs_cluster.acervo.id
  task_definition                   = aws_ecs_task_definition.acervo.arn
  launch_type                       = "FARGATE"
  desired_count                     = var.tarefas
  health_check_grace_period_seconds = 60

  network_configuration {
    subnets          = [for s in aws_subnet.privada : s.id]
    security_groups  = [aws_security_group.app.id]
    assign_public_ip = false
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.acervo.arn
    container_name   = "acervo"
    container_port   = 8080
  }

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  depends_on = [aws_lb_listener.http, aws_route_table_association.privada]
}
