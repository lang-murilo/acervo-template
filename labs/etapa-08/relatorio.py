"""Relatório diário do Acervo (Lambda, etapa 8).

Lê os itens pela API do Acervo, conta por tipo e grava um JSON no bucket das capas,
em relatorios/AAAA-MM-DD.json. Variáveis de ambiente: ACERVO_URL e BUCKET.
"""
import json
import os
import urllib.request
from collections import Counter
from datetime import datetime, timezone

import boto3

s3 = boto3.client("s3")


def lambda_handler(event, context):
    url = os.environ["ACERVO_URL"].rstrip("/") + "/api/itens"
    with urllib.request.urlopen(url, timeout=10) as resposta:
        dados = json.loads(resposta.read())

    agora = datetime.now(timezone.utc)
    relatorio = {
        "gerado_em": agora.isoformat(timespec="seconds"),
        "total": len(dados["itens"]),
        "por_tipo": dict(Counter(item["tipo"] for item in dados["itens"])),
        "banco": dados.get("banco"),
        "origem": "agendado" if event.get("source") in ("aws.scheduler", "aws.events") else "manual",
    }
    chave = f"relatorios/{agora:%Y-%m-%d}.json"
    s3.put_object(Bucket=os.environ["BUCKET"], Key=chave,
                  Body=json.dumps(relatorio, ensure_ascii=False, indent=2).encode(),
                  ContentType="application/json")
    print(json.dumps({"msg": "relatorio gravado", "chave": chave, **relatorio}, ensure_ascii=False))
    return relatorio
