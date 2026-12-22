# Etapa 3: security groups encadeados. internet -> ALB -> app -> banco.
# A porta 8080 no SG do app é para o container (etapa 7), que roda sem root.

resource "aws_security_group" "alb" {
  name        = "acervo-alb-sg"
  description = "Balanceador do Acervo - HTTP vindo da internet"
  vpc_id      = aws_vpc.acervo.id
  tags        = { Name = "acervo-alb-sg" }

  ingress {
    description = "HTTP da internet"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "app" {
  name        = "acervo-app-sg"
  description = "App do Acervo - HTTP vindo so do balanceador"
  vpc_id      = aws_vpc.acervo.id
  tags        = { Name = "acervo-app-sg" }

  ingress {
    description     = "EC2 (porta 80)"
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }
  ingress {
    description     = "Container (porta 8080)"
    from_port       = 8080
    to_port         = 8080
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "db" {
  name        = "acervo-db-sg"
  description = "Banco do Acervo - MySQL vindo so do app"
  vpc_id      = aws_vpc.acervo.id
  tags        = { Name = "acervo-db-sg" }

  ingress {
    description     = "MySQL do app"
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_security_group.app.id]
  }
}
