output "acervo_url" {
  description = "Endereço do Acervo"
  value       = "http://${aws_lb.acervo.dns_name}"
}

output "bucket_capas" {
  value = aws_s3_bucket.capas.bucket
}

output "db_host" {
  value = aws_db_instance.acervo.address
}

output "db_segredo_arn" {
  value = aws_db_instance.acervo.master_user_secret[0].secret_arn
}

output "role_execucao_arn" {
  value = aws_iam_role.execucao.arn
}

output "role_tarefa_arn" {
  value = aws_iam_role.tarefa.arn
}

output "subredes_privadas" {
  value = [for s in aws_subnet.privada : s.id]
}

output "sg_app" {
  value = aws_security_group.app.id
}
