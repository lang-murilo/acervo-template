#!/bin/bash
# Instala o Acervo numa EC2 com Amazon Linux 2023. Chamado pelo user-data do launch template.
# A configuracao (bucket, banco) nao fica aqui: o app le o Parameter Store (/acervo/*) sozinho.
set -euo pipefail

REPO="${ACERVO_REPO:-lang-murilo/acervo-template}"
RAMO="${ACERVO_RAMO:-main}"

dnf install -y python3 python3-pip
# boto3 (S3, Parameter Store, Secrets Manager) e pymysql (RDS). Sem eles, o app roda so no modo local.
pip3 install --quiet boto3 pymysql || echo "aviso: pip falhou; o Acervo vai rodar so com SQLite e disco local"

id acervo >/dev/null 2>&1 || useradd --system --no-create-home --shell /sbin/nologin acervo

# Baixa o repositorio inteiro (app e capas) num tar.gz, sem precisar de git.
curl -fsSL "https://codeload.github.com/${REPO}/tar.gz/${RAMO}" -o /tmp/acervo.tgz
rm -rf "/tmp/$(basename "$REPO")-${RAMO}"
tar -xzf /tmp/acervo.tgz -C /tmp
SRC="/tmp/$(basename "$REPO")-${RAMO}"

mkdir -p /opt/acervo /var/lib/acervo/capas
install -m 0644 "$SRC/app/acervo.py" /opt/acervo/acervo.py
install -m 0644 "$SRC/app/acervo.service" /etc/systemd/system/acervo.service
cp "$SRC"/capas/* /var/lib/acervo/capas/
chown -R acervo:acervo /var/lib/acervo

systemctl daemon-reload
systemctl enable --now acervo
