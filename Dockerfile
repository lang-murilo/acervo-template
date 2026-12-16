# Acervo em container. Base da galeria pública da AWS (sem limite de download do Docker Hub).
FROM public.ecr.aws/docker/library/python:3.12-slim

RUN pip install --no-cache-dir boto3 pymysql \
 && useradd --system --uid 10001 --no-create-home acervo

WORKDIR /app
COPY app/acervo.py /app/acervo.py
COPY capas/ /app/capas/

# Porta 8080: o container roda sem root, e porta abaixo de 1024 exige root.
# No ECS, a configuração vem de variáveis de ambiente (ACERVO_SSM=0).
ENV ACERVO_PORTA=8080 \
    ACERVO_CAPAS_DIR=/app/capas \
    ACERVO_SQLITE=/tmp/acervo.db \
    ACERVO_SSM=0 \
    PYTHONUNBUFFERED=1

USER 10001
EXPOSE 8080
CMD ["python", "/app/acervo.py"]
