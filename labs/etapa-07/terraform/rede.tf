# Etapa 3: VPC em 2 zonas, sub-redes públicas e privadas, internet gateway, um NAT e as rotas.

data "aws_availability_zones" "disponiveis" {
  state = "available"
}

locals {
  zonas = slice(data.aws_availability_zones.disponiveis.names, 0, 2)
  publicas = {
    a = { cidr = "10.0.0.0/24", zona = local.zonas[0] }
    b = { cidr = "10.0.1.0/24", zona = local.zonas[1] }
  }
  privadas = {
    a = { cidr = "10.0.10.0/24", zona = local.zonas[0] }
    b = { cidr = "10.0.11.0/24", zona = local.zonas[1] }
  }
}

resource "aws_vpc" "acervo" {
  cidr_block           = "10.0.0.0/16"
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

resource "aws_eip" "nat" {
  domain     = "vpc"
  depends_on = [aws_internet_gateway.acervo]
  tags       = { Name = "acervo-nat-eip" }
}

resource "aws_nat_gateway" "acervo" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.publica["a"].id
  tags          = { Name = "acervo-nat" }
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
