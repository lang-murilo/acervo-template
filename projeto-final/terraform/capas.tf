# Etapa 5: bucket das capas, versionado. As capas sobem junto.

resource "aws_s3_bucket" "capas" {
  bucket        = "acervo-capas-${data.aws_caller_identity.atual.account_id}"
  force_destroy = true # deixa o destroy apagar o bucket com objetos dentro (só em lab)
}

resource "aws_s3_bucket_versioning" "capas" {
  bucket = aws_s3_bucket.capas.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "capas" {
  bucket     = aws_s3_bucket.capas.id
  depends_on = [aws_s3_bucket_versioning.capas]
  rule {
    id     = "versoes-antigas"
    status = "Enabled"
    filter {}
    noncurrent_version_expiration {
      noncurrent_days = 7
    }
  }
}

resource "aws_s3_object" "capa" {
  for_each     = fileset(local.capas_dir, "*.svg")
  bucket       = aws_s3_bucket.capas.id
  key          = "capas/${each.value}"
  source       = "${local.capas_dir}/${each.value}"
  etag         = filemd5("${local.capas_dir}/${each.value}")
  content_type = "image/svg+xml"
}

resource "aws_ssm_parameter" "bucket" {
  name  = "/acervo/bucket"
  type  = "String"
  value = aws_s3_bucket.capas.bucket
}
