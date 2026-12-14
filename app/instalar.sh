#!/bin/bash
# Instala o Acervo numa EC2 com Amazon Linux 2023. Chamado pelo user-data do launch template.
set -euo pipefail

REPO="${ACERVO_REPO:-https://raw.githubusercontent.com/lang-murilo/acervo-template/main}"

dnf install -y python3
id acervo >/dev/null 2>&1 || useradd --system --no-create-home --shell /sbin/nologin acervo
mkdir -p /opt/acervo
curl -fsSL "$REPO/app/acervo.py" -o /opt/acervo/acervo.py
curl -fsSL "$REPO/app/acervo.service" -o /etc/systemd/system/acervo.service
systemctl daemon-reload
systemctl enable --now acervo
