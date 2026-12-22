output "acervo_url" {
  description = "Endereço do Acervo"
  value       = "http://${aws_lb.acervo.dns_name}"
}

output "bucket_capas" {
  value = aws_s3_bucket.capas.bucket
}

output "dashboard" {
  value = "https://${data.aws_region.atual.region}.console.aws.amazon.com/cloudwatch/home#dashboards/dashboard/${aws_cloudwatch_dashboard.acervo.dashboard_name}"
}
