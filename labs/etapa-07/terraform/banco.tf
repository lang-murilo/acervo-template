# Etapa 6: RDS MySQL nas sub-redes privadas, com a senha gerada e guardada pelo Secrets Manager.

resource "aws_db_subnet_group" "acervo" {
  name       = "acervo-db-subnets"
  subnet_ids = [for s in aws_subnet.privada : s.id]
}

resource "aws_db_instance" "acervo" {
  identifier                  = "acervo-db"
  engine                      = "mysql"
  engine_version              = "8.0"
  instance_class              = "db.t3.micro"
  allocated_storage           = 20
  storage_type                = "gp3"
  storage_encrypted           = true
  db_name                     = "acervo"
  username                    = "admin"
  manage_master_user_password = true
  db_subnet_group_name        = aws_db_subnet_group.acervo.name
  vpc_security_group_ids      = [aws_security_group.db.id]
  publicly_accessible         = false
  multi_az                    = false
  backup_retention_period     = 1
  deletion_protection         = false
  skip_final_snapshot         = true # só em lab: em produção, guarde o snapshot final
  apply_immediately           = true
}

resource "aws_ssm_parameter" "db_host" {
  name  = "/acervo/db-host"
  type  = "String"
  value = aws_db_instance.acervo.address
}

resource "aws_ssm_parameter" "db_segredo" {
  name  = "/acervo/db-segredo"
  type  = "String"
  value = aws_db_instance.acervo.master_user_secret[0].secret_arn
}
