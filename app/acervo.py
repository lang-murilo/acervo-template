#!/usr/bin/env python3
"""Acervo: catálogo de livros e discos do curso AWS Architect Professional (LINUXtips).

O mesmo app serve todas as etapas. O que muda é onde ele guarda as coisas:

  Banco:  SQLite local (padrão)  ->  RDS MySQL (quando existe /acervo/db-host)
  Capas:  disco local (padrão)   ->  bucket S3 (quando existe /acervo/bucket)

A configuração vem de variáveis de ambiente ou, na EC2, do Parameter Store
(parâmetros /acervo/bucket, /acervo/db-host e /acervo/db-segredo), relido a cada 60 s.

Rotas:
  GET  /             página do acervo, com quem atendeu e onde estão banco e capas
  GET  /health       verificação de saúde do balanceador (não consulta o banco)
  GET  /api/itens    itens em JSON
  GET  /capa/<nome>  imagem da capa
  GET  /caos         erro 500 de propósito, para testar alarmes
  POST /itens        adiciona um item (formulário da página)

Variáveis de ambiente (todas opcionais):
  ACERVO_PORTA (80), ACERVO_SQLITE, ACERVO_CAPAS_DIR, ACERVO_SSM (1 = ler o Parameter Store),
  ACERVO_BUCKET, ACERVO_DB_HOST, ACERVO_DB_NOME (acervo), ACERVO_DB_SEGREDO (ARN no Secrets Manager),
  ACERVO_DB_USUARIO e ACERVO_DB_SENHA (alternativa ao segredo), AWS_REGION (us-east-1).

Só a biblioteca padrão é obrigatória. boto3 (S3, SSM, Secrets Manager) e pymysql (RDS)
são importados apenas quando a configuração pede.
"""
import html
import json
import os
import re
import socket
import sqlite3
import threading
import time
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs

VERSAO = "1.2"
PORTA = int(os.environ.get("ACERVO_PORTA", "80"))
SQLITE = os.environ.get("ACERVO_SQLITE", "/var/lib/acervo/acervo.db")
CAPAS_DIR = os.environ.get("ACERVO_CAPAS_DIR", "/var/lib/acervo/capas")
USAR_SSM = os.environ.get("ACERVO_SSM", "1") == "1"
DB_NOME = os.environ.get("ACERVO_DB_NOME", "acervo")
REGIAO = os.environ.get("AWS_REGION") or os.environ.get("AWS_DEFAULT_REGION") or "us-east-1"
TIPOS = ("livro", "vinil", "CD", "DVD")
LIMITE_CORPO = 10_000
NOME_CAPA = re.compile(r"^[a-z0-9-]{1,40}\.(svg|png|jpg)$")
TIPO_CAPA = {"svg": "image/svg+xml", "png": "image/png", "jpg": "image/jpeg"}

ITENS_INICIAIS = [
    (1, "livro", "Sobre a brevidade da vida", "Sêneca", "01.svg"),
    (2, "livro", "A arte de viver", "Epicteto", "02.svg"),
    (3, "livro", "O banquete", "Platão", "03.svg"),
    (4, "livro", "Poesias", "Fernando Pessoa", "04.svg"),
    (5, "livro", "Baú de espantos", "Mario Quintana", "05.svg"),
    (6, "livro", "A igreja do diabo", "Machado de Assis", "06.svg"),
    (7, "livro", "Crepúsculo dos ídolos", "Nietzsche", "07.svg"),
    (8, "CD", "Back to Black", "Amy Winehouse", "08.svg"),
    (9, "CD", "Little Broken Hearts", "Norah Jones", "09.svg"),
    (10, "CD", "The Best of Simon & Garfunkel", "Simon & Garfunkel", "10.svg"),
    (11, "DVD", "The Pink Floyd & Syd Barrett Story", "Pink Floyd", "11.svg"),
    (12, "livro", "Meditações", "Marco Aurélio", "12.svg"),
    (13, "livro", "Cancioneiro", "Fernando Pessoa", "13.svg"),
    (14, "livro", "Fernão Capelo Gaivota", "Richard Bach", "14.svg"),
    (15, "livro", "Cem sonetos de amor", "Pablo Neruda", "15.svg"),
    (16, "livro", "Zadig ou o destino", "Voltaire", "16.svg"),
    (17, "livro", "Werther", "Goethe", "17.svg"),
    (18, "livro", "Um inimigo do povo", "Ibsen", "18.svg"),
    (19, "livro", "Discurso do método", "Descartes", "19.svg"),
    (20, "livro", "O eterno marido", "Dostoiévski", "20.svg"),
    (21, "livro", "Crime e castigo", "Dostoiévski", "21.svg"),
    (22, "livro", "Laranja mecânica", "Anthony Burgess", "22.svg"),
    (23, "livro", "O poderoso chefão", "Mario Puzo", "23.svg"),
    (24, "livro", "O príncipe", "Maquiavel", "24.svg"),
    (25, "livro", "Do contrato social", "Rousseau", "25.svg"),
    (26, "livro", "Cadeira de balanço", "Carlos Drummond de Andrade", "26.svg"),
    (27, "livro", "O aprendiz de feiticeiro", "Mario Quintana", "27.svg"),
    (28, "livro", "Rota 66", "Caco Barcellos", "28.svg"),
    (29, "livro", "Syd Barrett: Crazy Diamond", "Mike Watkinson e Pete Anderson", "29.svg"),
    (30, "livro", "As raízes do rock", "Florent Mazzoleni", "30.svg"),
    (31, "livro", "Clapton", "Eric Clapton", "31.svg"),
    (32, "livro", "No tempo de Noel Rosa", "Almirante", "32.svg"),
    (33, "livro", "Dewey: um gato entre livros", "Vicki Myron", "33.svg"),
    (34, "vinil", "Edição dupla em 2 LPs", "Nat King Cole", "34.svg"),
    (35, "CD", "Live at the BBC", "The Beatles", "35.svg"),
    (36, "CD", "Barão Vermelho ao vivo", "Barão Vermelho", "36.svg"),
    (37, "DVD", "Inside The Doors 1967-1969", "The Doors", "37.svg"),
    (38, "DVD", "On the Beat Club", "The Beatles", "38.svg"),
]


def log(nivel, msg, **extra):
    registro = {"ts": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()), "nivel": nivel, "msg": msg}
    registro.update(extra)
    print(json.dumps(registro, ensure_ascii=False), flush=True)


# ---------- quem sou eu: EC2 (IMDSv2), ECS (metadata v4) ou fora da AWS ----------

def metadados():
    ecs = os.environ.get("ECS_CONTAINER_METADATA_URI_V4")
    if ecs:
        try:
            tarefa = json.loads(urllib.request.urlopen(f"{ecs}/task", timeout=2).read())
            return "tarefa " + tarefa["TaskARN"].rsplit("/", 1)[-1][:12], tarefa.get("AvailabilityZone", "?")
        except (OSError, ValueError, KeyError):
            return socket.gethostname(), "ECS"
    base = "http://169.254.169.254/latest"
    try:
        pedido = urllib.request.Request(f"{base}/api/token", method="PUT",
                                        headers={"X-aws-ec2-metadata-token-ttl-seconds": "21600"})
        token = urllib.request.urlopen(pedido, timeout=1).read().decode()

        def ler(caminho):
            r = urllib.request.Request(f"{base}/meta-data/{caminho}", headers={"X-aws-ec2-metadata-token": token})
            return urllib.request.urlopen(r, timeout=1).read().decode()

        return ler("instance-id"), ler("placement/availability-zone")
    except OSError:
        return socket.gethostname(), "fora da AWS"


INSTANCIA, ZONA = metadados()

# ---------- clientes AWS (boto3 só quando precisa) ----------

_clientes = {}
_trava = threading.Lock()


def cliente(servico):
    with _trava:
        if servico not in _clientes:
            import boto3
            _clientes[servico] = boto3.client(servico, region_name=REGIAO)
        return _clientes[servico]


# ---------- configuração: ambiente, depois Parameter Store ----------

_ssm = {"quando": -1000.0, "valores": {}, "avisou": False}


def config():
    agora = time.monotonic()
    if USAR_SSM and agora - _ssm["quando"] > 60:
        _ssm["quando"] = agora
        try:
            r = cliente("ssm").get_parameters(Names=["/acervo/bucket", "/acervo/db-host", "/acervo/db-segredo"])
            _ssm["valores"] = {p["Name"].rsplit("/", 1)[1]: p["Value"] for p in r["Parameters"]}
        except ImportError:
            if not _ssm["avisou"]:
                log("aviso", "boto3 ausente: Parameter Store, S3 e Secrets Manager desligados")
                _ssm["avisou"] = True
        except Exception as erro:  # sem permissão, sem rede: segue com o que tem
            log("aviso", "não consegui ler o Parameter Store", erro=str(erro))
    v = _ssm["valores"]
    return {
        "bucket": os.environ.get("ACERVO_BUCKET") or v.get("bucket", ""),
        "db_host": os.environ.get("ACERVO_DB_HOST") or v.get("db-host", ""),
        "db_segredo": os.environ.get("ACERVO_DB_SEGREDO") or v.get("db-segredo", ""),
    }


# ---------- banco: SQLite local ou MySQL no RDS ----------

_segredos = {}
_prontos = set()


def credenciais(segredo, renovar=False):
    if not segredo:
        return {"username": os.environ.get("ACERVO_DB_USUARIO", "admin"),
                "password": os.environ.get("ACERVO_DB_SENHA", "")}
    if renovar or segredo not in _segredos:
        valor = cliente("secretsmanager").get_secret_value(SecretId=segredo)["SecretString"]
        _segredos[segredo] = json.loads(valor)
    return _segredos[segredo]


def conectar(cfg):
    """Devolve (conexão, marcador de parâmetro, descrição do banco)."""
    if not cfg["db_host"]:
        pasta = os.path.dirname(SQLITE)
        if pasta:
            os.makedirs(pasta, exist_ok=True)
        return sqlite3.connect(SQLITE), "?", "SQLite local desta instância"
    import pymysql
    for tentativa in (1, 2):
        cred = credenciais(cfg["db_segredo"], renovar=tentativa == 2)
        try:
            con = pymysql.connect(host=cfg["db_host"], user=cred["username"], password=cred["password"],
                                  database=DB_NOME, connect_timeout=5, charset="utf8mb4", autocommit=True)
            return con, "%s", f"RDS MySQL ({cfg['db_host'].split('.')[0]})"
        except pymysql.err.OperationalError as erro:
            if tentativa == 1 and erro.args and erro.args[0] == 1045:  # senha trocou (rotação)
                log("aviso", "senha recusada, relendo o segredo")
                continue
            raise
    raise RuntimeError("inalcançável")


def preparar(con, mysql):
    chave = "mysql" if mysql else "sqlite"
    if chave in _prontos:
        return
    cur = con.cursor()
    if mysql:
        cur.execute("CREATE TABLE IF NOT EXISTS itens (id INT AUTO_INCREMENT PRIMARY KEY,"
                    " tipo VARCHAR(10) NOT NULL, titulo VARCHAR(200) NOT NULL,"
                    " autor VARCHAR(200) NOT NULL, capa VARCHAR(60)) CHARACTER SET utf8mb4")
        cur.executemany("INSERT IGNORE INTO itens (id, tipo, titulo, autor, capa) VALUES (%s, %s, %s, %s, %s)",
                        ITENS_INICIAIS)
    else:
        cur.execute("CREATE TABLE IF NOT EXISTS itens (id INTEGER PRIMARY KEY AUTOINCREMENT,"
                    " tipo TEXT NOT NULL, titulo TEXT NOT NULL, autor TEXT NOT NULL, capa TEXT)")
        cur.executemany("INSERT OR IGNORE INTO itens (id, tipo, titulo, autor, capa) VALUES (?, ?, ?, ?, ?)",
                        ITENS_INICIAIS)
        con.commit()
    _prontos.add(chave)


def listar(cfg):
    con, _, descricao = conectar(cfg)
    try:
        preparar(con, bool(cfg["db_host"]))
        cur = con.cursor()
        cur.execute("SELECT id, tipo, titulo, autor, capa FROM itens ORDER BY id")
        linhas = cur.fetchall()
    finally:
        con.close()
    itens = [{"id": i, "tipo": t, "titulo": ti, "autor": a, "capa": c} for i, t, ti, a, c in linhas]
    return itens, descricao


def adicionar(cfg, tipo, titulo, autor):
    con, m, _ = conectar(cfg)
    try:
        preparar(con, bool(cfg["db_host"]))
        con.cursor().execute(f"INSERT INTO itens (tipo, titulo, autor) VALUES ({m}, {m}, {m})", (tipo, titulo, autor))
        con.commit()
    finally:
        con.close()


# ---------- capas: disco local ou S3 ----------

def ler_capa(cfg, nome):
    """Devolve os bytes da capa ou None se não existir."""
    if cfg["bucket"]:
        try:
            return cliente("s3").get_object(Bucket=cfg["bucket"], Key=f"capas/{nome}")["Body"].read()
        except Exception as erro:
            codigo = getattr(erro, "response", {}).get("Error", {}).get("Code", "")
            if codigo in ("NoSuchKey", "404"):
                return None
            raise
    caminho = os.path.join(CAPAS_DIR, nome)
    if not os.path.isfile(caminho):
        return None
    with open(caminho, "rb") as arquivo:
        return arquivo.read()


# ---------- página ----------

def pagina(itens, banco, cfg):
    e = html.escape
    capas = f"bucket S3 {cfg['bucket']}" if cfg["bucket"] else "disco local desta instância"
    cartoes = []
    for i in itens:
        imagem = (f'<img src="/capa/{e(i["capa"])}" alt="sem capa" loading="lazy">' if i["capa"]
                  else '<div class="semcapa">sem capa</div>')
        cartoes.append(f'<div class="item">{imagem}<b>{e(i["titulo"])}</b><span>{e(i["autor"])}</span>'
                       f'<small>{e(i["tipo"])}</small></div>')
    opcoes = "".join(f"<option>{t}</option>" for t in TIPOS)
    return f"""<!doctype html>
<html lang="pt-BR"><head><meta charset="utf-8"><title>Acervo</title>
<style>
 body {{ font-family: system-ui, sans-serif; max-width: 980px; margin: 2rem auto; padding: 0 1rem; color: #222; }}
 .quem {{ background: #f3efe6; border-left: 4px solid #b5651d; padding: .6rem 1rem; line-height: 1.6; }}
 .grade {{ display: grid; grid-template-columns: repeat(auto-fill, minmax(170px, 1fr)); gap: 1rem; margin: 1.5rem 0; }}
 .item {{ display: flex; flex-direction: column; gap: .2rem; }}
 .item img, .semcapa {{ width: 100%; aspect-ratio: 1; object-fit: cover; background: #ddd; border-radius: 4px; }}
 .semcapa {{ display: flex; align-items: center; justify-content: center; color: #777; }}
 .item span {{ color: #555; }} .item small, footer {{ color: #888; }}
</style></head><body>
<h1>Acervo</h1>
<p class="quem">Atendido por <b>{e(INSTANCIA)}</b>, na zona <b>{e(ZONA)}</b>.<br>
Banco: <b>{e(banco)}</b>.<br>Capas: <b>{e(capas)}</b>.</p>
<div class="grade">{''.join(cartoes)}</div>
<form method="post" action="/itens">
 <select name="tipo">{opcoes}</select>
 <input name="titulo" placeholder="Título" required maxlength="200">
 <input name="autor" placeholder="Autor ou artista" required maxlength="200">
 <button>Adicionar</button>
</form>
<footer><p>Acervo {VERSAO} - AWS Architect Professional, LINUXtips</p></footer>
</body></html>"""


# ---------- HTTP ----------

class Acervo(BaseHTTPRequestHandler):
    server_version = "Acervo"
    protocol_version = "HTTP/1.1"

    def handle_one_request(self):
        self._t0 = time.monotonic()
        super().handle_one_request()

    def responder(self, status, corpo, tipo="text/plain; charset=utf-8", extra=None):
        dados = corpo if isinstance(corpo, bytes) else corpo.encode()
        self.send_response(status)
        self.send_header("Content-Type", tipo)
        self.send_header("Content-Length", str(len(dados)))
        for chave, valor in (extra or {}).items():
            self.send_header(chave, valor)
        self.end_headers()
        self.wfile.write(dados)

    def falhar(self, erro):
        log("erro", "falha atendendo pedido", caminho=self.path, erro=f"{type(erro).__name__}: {erro}")
        self.responder(500, "erro interno: veja os logs do app\n")

    def do_GET(self):
        try:
            if self.path == "/health":
                self.responder(200, "ok\n")
            elif self.path == "/caos":
                log("erro", "caos: erro 500 de propósito", caminho=self.path)
                self.responder(500, "caos: erro de propósito para testar o alarme\n")
            elif self.path == "/api/itens":
                cfg = config()
                itens, banco = listar(cfg)
                corpo = json.dumps({"instancia": INSTANCIA, "zona": ZONA, "banco": banco,
                                    "capas": cfg["bucket"] or "disco local", "itens": itens}, ensure_ascii=False)
                self.responder(200, corpo, "application/json; charset=utf-8")
            elif self.path.startswith("/capa/"):
                nome = self.path[len("/capa/"):]
                if not NOME_CAPA.match(nome):
                    self.responder(404, "não encontrado\n")
                    return
                dados = ler_capa(config(), nome)
                if dados is None:
                    self.responder(404, "capa não encontrada\n")
                else:
                    self.responder(200, dados, TIPO_CAPA[nome.rsplit(".", 1)[1]], {"Cache-Control": "max-age=60"})
            elif self.path == "/":
                cfg = config()
                itens, banco = listar(cfg)
                self.responder(200, pagina(itens, banco, cfg), "text/html; charset=utf-8")
            else:
                self.responder(404, "não encontrado\n")
        except Exception as erro:
            self.falhar(erro)

    def do_POST(self):
        try:
            if self.path != "/itens":
                self.responder(404, "não encontrado\n")
                return
            tamanho = int(self.headers.get("Content-Length") or 0)
            if tamanho > LIMITE_CORPO:
                self.responder(413, "corpo grande demais\n")
                return
            campos = parse_qs(self.rfile.read(tamanho).decode("utf-8", "replace"))
            tipo = campos.get("tipo", [""])[0]
            titulo = campos.get("titulo", [""])[0].strip()[:200]
            autor = campos.get("autor", [""])[0].strip()[:200]
            if tipo not in TIPOS or not titulo or not autor:
                self.responder(400, "tipo, título e autor são obrigatórios\n")
                return
            adicionar(config(), tipo, titulo, autor)
            self.responder(303, "", extra={"Location": "/"})
        except Exception as erro:
            self.falhar(erro)

    def log_request(self, code="-", size="-"):
        try:
            status = int(code)
        except (TypeError, ValueError):
            status = str(code)
        origem = self.headers.get("X-Forwarded-For", self.client_address[0]) if self.headers else self.client_address[0]
        ms = round((time.monotonic() - getattr(self, "_t0", time.monotonic())) * 1000, 1)
        log("acesso", f"{self.command} {self.path} {status}", metodo=self.command, caminho=self.path,
            status=status, ms=ms, origem=origem, instancia=INSTANCIA)

    def log_message(self, formato, *args):
        log("aviso", formato % args)


if __name__ == "__main__":
    log("info", f"Acervo {VERSAO} na porta {PORTA}", instancia=INSTANCIA, zona=ZONA)
    ThreadingHTTPServer(("0.0.0.0", PORTA), Acervo).serve_forever()
