# Missão da etapa 2: versionar em Terraform a role do app criada na etapa 1.
# Complete os trechos marcados com TODO. O exemplo do lab (labs/etapa-02/terraform) ajuda.

resource "aws_iam_role" "app" {
  name = "acervo-app"

  # TODO: política de confiança. Quem pode assumir esta role?
  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = []
  })
}

resource "aws_iam_role_policy" "ler_capas" {
  name = "ler-capas"
  role = aws_iam_role.app.id

  # TODO: política de permissão. Listar o bucket e ler os objetos de acervo-capas-*.
  # Lembre: ListBucket vai no ARN do bucket, GetObject no ARN dos objetos (/*).
  policy = jsonencode({
    Version   = "2012-10-17"
    Statement = []
  })
}

# TODO: o instance profile que liga esta role a uma EC2.
# Use resource "aws_iam_instance_profile" "app", com name = "acervo-app".
# As etapas seguintes usam esse nome (aws_iam_instance_profile.app).
