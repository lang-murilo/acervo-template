# Etapa 5: bucket das capas, privado, versionado, só HTTPS. As capas sobem junto.

resource "aws_s3_bucket" "capas" {
  bucket        = "acervo-capas-${data.aws_caller_identity.atual.account_id}"
  force_destroy = true # deixa o destroy apagar o bucket com objetos dentro (só em lab)
}

resource "aws_s3_bucket_public_access_block" "capas" {
  bucket                  = aws_s3_bucket.capas.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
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

resource "aws_s3_bucket_policy" "capas" {
  bucket     = aws_s3_bucket.capas.id
  depends_on = [aws_s3_bucket_public_access_block.capas]
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "SoHttps"
      Effect    = "Deny"
      Principal = "*"
      Action    = "s3:*"
      Resource  = [aws_s3_bucket.capas.arn, "${aws_s3_bucket.capas.arn}/*"]
      Condition = { Bool = { "aws:SecureTransport" = "false" } }
    }]
  })
}

resource "aws_s3_object" "capa" {
  for_each     = fileset("${path.module}/../../../capas", "*.svg")
  bucket       = aws_s3_bucket.capas.id
  key          = "capas/${each.value}"
  source       = "${path.module}/../../../capas/${each.value}"
  etag         = filemd5("${path.module}/../../../capas/${each.value}")
  content_type = "image/svg+xml"
}

resource "aws_ssm_parameter" "bucket" {
  name  = "/acervo/bucket"
  type  = "String"
  value = aws_s3_bucket.capas.bucket
}
