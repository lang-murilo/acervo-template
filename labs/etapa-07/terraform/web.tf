# Etapa 4: o app em EC2, com launch template, Auto Scaling em 2 zonas e ALB.
# Etapa 7: o target group do ECS (tipo ip, porta 8080) já fica pronto ao lado.

data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

resource "aws_launch_template" "acervo" {
  name          = "acervo-lt"
  image_id      = data.aws_ssm_parameter.al2023.value
  instance_type = "t3.micro"

  iam_instance_profile {
    name = aws_iam_instance_profile.app.name
  }
  vpc_security_group_ids = [aws_security_group.app.id]

  metadata_options {
    http_tokens = "required"
  }

  user_data = base64encode(<<-EOF
    #!/bin/bash
    curl -fsSL https://raw.githubusercontent.com/lang-murilo/acervo-template/main/app/instalar.sh | bash
  EOF
  )

  tag_specifications {
    resource_type = "instance"
    tags          = { Name = "acervo-app", Projeto = "acervo" }
  }
}

resource "aws_lb" "acervo" {
  name               = "acervo-alb"
  load_balancer_type = "application"
  internal           = false
  subnets            = [for s in aws_subnet.publica : s.id]
  security_groups    = [aws_security_group.alb.id]
}

resource "aws_lb_target_group" "ec2" {
  name                 = "acervo-tg"
  port                 = 80
  protocol             = "HTTP"
  target_type          = "instance"
  vpc_id               = aws_vpc.acervo.id
  deregistration_delay = 30
  health_check {
    path                = "/health"
    interval            = 10
    healthy_threshold   = 2
    unhealthy_threshold = 2
  }
}

resource "aws_lb_target_group" "ecs" {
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
  # Os dois target groups já nascem no listener: EC2 com 100% do tráfego, ECS com 0%.
  # Assim o acervo-ecs-tg fica associado ao ALB e o console do ECS consegue usá-lo.
  default_action {
    type = "forward"
    forward {
      target_group {
        arn    = aws_lb_target_group.ec2.arn
        weight = 100
      }
      target_group {
        arn    = aws_lb_target_group.ecs.arn
        weight = 0
      }
    }
  }

  # Na etapa 7 você muda os pesos no console. O Terraform não desfaz.
  lifecycle {
    ignore_changes = [default_action]
  }
}

resource "aws_autoscaling_group" "acervo" {
  name                      = "acervo-asg"
  min_size                  = 2
  max_size                  = 4
  desired_capacity          = 2
  vpc_zone_identifier       = [for s in aws_subnet.privada : s.id]
  target_group_arns         = [aws_lb_target_group.ec2.arn]
  health_check_type         = "ELB"
  health_check_grace_period = 180

  # Não espera as instâncias subirem. Numa conta nova, a primeira atividade do ASG pode falhar
  # enquanto a service-linked role do Auto Scaling ainda está propagando; o ASG tenta de novo sozinho.
  wait_for_capacity_timeout = "0"

  launch_template {
    id      = aws_launch_template.acervo.id
    version = aws_launch_template.acervo.latest_version
  }

  # As instâncias precisam do NAT para instalar o app e dos parâmetros para achar bucket e banco.
  depends_on = [aws_route_table_association.privada, aws_ssm_parameter.db_host, aws_ssm_parameter.bucket]

  # Na etapa 7 você zera o grupo no console, quando o ECS assume.
  lifecycle {
    ignore_changes = [min_size, desired_capacity]
  }
}

resource "aws_autoscaling_policy" "cpu" {
  name                   = "cpu-50"
  autoscaling_group_name = aws_autoscaling_group.acervo.name
  policy_type            = "TargetTrackingScaling"
  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }
    target_value = 50
  }
}

resource "aws_cloudwatch_log_group" "app" {
  name              = "/acervo/app"
  retention_in_days = 7
}
