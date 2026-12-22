# Etapa 3: VPC em 2 zonas, sub-redes públicas e privadas, internet gateway, NAT regional e as rotas.

data "aws_availability_zones" "disponiveis" {
  state = "available"
}

locals {
  zonas = slice(data.aws_availability_zones.disponiveis.names, 0, 2)
  publicas = {
    a = { cidr = "10.20.0.0/24", zona = local.zonas[0] }
    b = { cidr = "10.20.1.0/24", zona = local.zonas[1] }
  }
  privadas = {
    a = { cidr = "10.20.10.0/24", zona = local.zonas[0] }
    b = { cidr = "10.20.11.0/24", zona = local.zonas[1] }
  }
}

resource "aws_vpc" "acervo" {
  cidr_block           = "10.20.0.0/20"
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = { Name = "acervo-vpc" }
}

resource "aws_internet_gateway" "acervo" {
  vpc_id = aws_vpc.acervo.id
  tags   = { Name = "acervo-igw" }
}

resource "aws_subnet" "publica" {
  for_each          = local.publicas
  vpc_id            = aws_vpc.acervo.id
  cidr_block        = each.value.cidr
  availability_zone = each.value.zona
  tags              = { Name = "acervo-publica-${each.key}" }
}

resource "aws_subnet" "privada" {
  for_each          = local.privadas
  vpc_id            = aws_vpc.acervo.id
  cidr_block        = each.value.cidr
  availability_zone = each.value.zona
  tags              = { Name = "acervo-privada-${each.key}" }
}

# NAT regional: um só para a VPC, sem sub-rede pública; ele acompanha as zonas onde há carga.
resource "aws_nat_gateway" "acervo" {
  availability_mode = "regional"
  connectivity_type = "public"
  vpc_id            = aws_vpc.acervo.id
  depends_on        = [aws_internet_gateway.acervo]
  tags              = { Name = "acervo-nat" }
}

resource "aws_route_table" "publica" {
  vpc_id = aws_vpc.acervo.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.acervo.id
  }
  tags = { Name = "acervo-rt-publica" }
}

resource "aws_route_table_association" "publica" {
  for_each       = aws_subnet.publica
  subnet_id      = each.value.id
  route_table_id = aws_route_table.publica.id
}

resource "aws_route_table" "privada" {
  vpc_id = aws_vpc.acervo.id
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.acervo.id
  }
  tags = { Name = "acervo-rt-privada" }
}

resource "aws_route_table_association" "privada" {
  for_each       = aws_subnet.privada
  subnet_id      = each.value.id
  route_table_id = aws_route_table.privada.id
}
