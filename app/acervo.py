#!/usr/bin/env python3
"""Acervo: catálogo de livros e discos do curso AWS Architect Professional (LINUXtips).

Só usa a biblioteca padrão do Python. Versão da etapa 4: banco SQLite local, um por instância.

Rotas:
  GET  /           página do acervo, com a instância e a zona que atenderam
  GET  /health     verificação de saúde do balanceador
  GET  /api/itens  itens em JSON
  POST /itens      adiciona um item (formulário da página)

Configuração por variável de ambiente:
  ACERVO_PORTA   porta HTTP (padrão 80)
  ACERVO_SQLITE  caminho do banco SQLite (padrão /var/lib/acervo/acervo.db)
"""
import html
import json
import os
import socket
import sqlite3
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs

VERSAO = "etapa-04"
PORTA = int(os.environ.get("ACERVO_PORTA", "80"))
BANCO = os.environ.get("ACERVO_SQLITE", "/var/lib/acervo/acervo.db")
TIPOS = ("livro", "vinil", "CD", "DVD")
LIMITE_CORPO = 10_000

ITENS_INICIAIS = [
    ("livro", "Sobre a brevidade da vida", "Sêneca"),
    ("livro", "A arte de viver", "Epicteto"),
    ("livro", "O banquete", "Platão"),
    ("livro", "Poesias", "Fernando Pessoa"),
    ("livro", "Baú de espantos", "Mario Quintana"),
    ("livro", "A igreja do diabo", "Machado de Assis"),
    ("livro", "Crepúsculo dos ídolos", "Nietzsche"),
    ("CD", "Back to Black", "Amy Winehouse"),
    ("CD", "Little Broken Hearts", "Norah Jones"),
    ("CD", "The Best of Simon & Garfunkel", "Simon & Garfunkel"),
    ("DVD", "The Pink Floyd & Syd Barrett Story", "Pink Floyd"),
]


def metadados():
    """Devolve (instância, zona) pelo IMDSv2. Fora da EC2, devolve o hostname."""
    base = "http://169.254.169.254/latest"
    try:
        pedido = urllib.request.Request(
            f"{base}/api/token", method="PUT",
            headers={"X-aws-ec2-metadata-token-ttl-seconds": "21600"})
        token = urllib.request.urlopen(pedido, timeout=1).read().decode()

        def ler(caminho):
            r = urllib.request.Request(f"{base}/meta-data/{caminho}",
                                       headers={"X-aws-ec2-metadata-token": token})
            return urllib.request.urlopen(r, timeout=1).read().decode()

        return ler("instance-id"), ler("placement/availability-zone")
    except OSError:
        return socket.gethostname(), "fora da AWS"


INSTANCIA, ZONA = metadados()


def conectar():
    pasta = os.path.dirname(BANCO)
    if pasta:
        os.makedirs(pasta, exist_ok=True)
    con = sqlite3.connect(BANCO)
    con.execute(
        "CREATE TABLE IF NOT EXISTS itens ("
        " id INTEGER PRIMARY KEY AUTOINCREMENT,"
        " tipo TEXT NOT NULL, titulo TEXT NOT NULL, autor TEXT NOT NULL)")
    if con.execute("SELECT COUNT(*) FROM itens").fetchone()[0] == 0:
        con.executemany("INSERT INTO itens (tipo, titulo, autor) VALUES (?, ?, ?)", ITENS_INICIAIS)
        con.commit()
    return con


def listar():
    con = conectar()
    try:
        linhas = con.execute("SELECT id, tipo, titulo, autor FROM itens ORDER BY id").fetchall()
    finally:
        con.close()
    return [{"id": i, "tipo": t, "titulo": ti, "autor": a} for i, t, ti, a in linhas]


def adicionar(tipo, titulo, autor):
    con = conectar()
    try:
        con.execute("INSERT INTO itens (tipo, titulo, autor) VALUES (?, ?, ?)", (tipo, titulo, autor))
        con.commit()
    finally:
        con.close()


def pagina(itens):
    e = html.escape
    linhas = "\n".join(
        f"<tr><td>{e(i['tipo'])}</td><td>{e(i['titulo'])}</td><td>{e(i['autor'])}</td></tr>"
        for i in itens)
    opcoes = "".join(f"<option>{t}</option>" for t in TIPOS)
    return f"""<!doctype html>
<html lang="pt-BR"><head><meta charset="utf-8"><title>Acervo</title>
<style>
 body {{ font-family: system-ui, sans-serif; max-width: 760px; margin: 2rem auto; padding: 0 1rem; color: #222; }}
 .quem {{ background: #f3efe6; border-left: 4px solid #b5651d; padding: .6rem 1rem; }}
 table {{ border-collapse: collapse; width: 100%; margin: 1rem 0; }}
 td, th {{ border-bottom: 1px solid #ddd; padding: .4rem; text-align: left; }}
 small {{ color: #777; }}
</style></head><body>
<h1>Acervo</h1>
<p class="quem">Você foi atendido pela instância <b>{e(INSTANCIA)}</b>, na zona <b>{e(ZONA)}</b>.<br>
Banco: SQLite local desta instância.</p>
<table><tr><th>Tipo</th><th>Título</th><th>Autor ou artista</th></tr>
{linhas}
</table>
<form method="post" action="/itens">
 <select name="tipo">{opcoes}</select>
 <input name="titulo" placeholder="Título" required maxlength="200">
 <input name="autor" placeholder="Autor ou artista" required maxlength="200">
 <button>Adicionar</button>
</form>
<p><small>Acervo {VERSAO} - AWS Architect Professional, LINUXtips</small></p>
</body></html>"""


class Acervo(BaseHTTPRequestHandler):
    server_version = "Acervo"

    def responder(self, status, corpo, tipo="text/html; charset=utf-8", extra=None):
        dados = corpo.encode()
        self.send_response(status)
        self.send_header("Content-Type", tipo)
        self.send_header("Content-Length", str(len(dados)))
        for chave, valor in (extra or {}).items():
            self.send_header(chave, valor)
        self.end_headers()
        self.wfile.write(dados)

    def do_GET(self):
        if self.path == "/health":
            self.responder(200, "ok\n", "text/plain; charset=utf-8")
        elif self.path == "/api/itens":
            corpo = json.dumps({"instancia": INSTANCIA, "zona": ZONA, "itens": listar()}, ensure_ascii=False)
            self.responder(200, corpo, "application/json; charset=utf-8")
        elif self.path == "/":
            self.responder(200, pagina(listar()))
        else:
            self.responder(404, "não encontrado\n", "text/plain; charset=utf-8")

    def do_POST(self):
        if self.path != "/itens":
            self.responder(404, "não encontrado\n", "text/plain; charset=utf-8")
            return
        tamanho = int(self.headers.get("Content-Length") or 0)
        if tamanho > LIMITE_CORPO:
            self.responder(413, "corpo grande demais\n", "text/plain; charset=utf-8")
            return
        campos = parse_qs(self.rfile.read(tamanho).decode("utf-8", "replace"))
        tipo = campos.get("tipo", [""])[0]
        titulo = campos.get("titulo", [""])[0].strip()[:200]
        autor = campos.get("autor", [""])[0].strip()[:200]
        if tipo not in TIPOS or not titulo or not autor:
            self.responder(400, "tipo, título e autor são obrigatórios\n", "text/plain; charset=utf-8")
            return
        adicionar(tipo, titulo, autor)
        self.responder(303, "", extra={"Location": "/"})

    def log_message(self, formato, *args):
        print(f"{self.address_string()} {formato % args}", flush=True)


if __name__ == "__main__":
    conectar().close()
    print(f"Acervo {VERSAO} na porta {PORTA} (instância {INSTANCIA}, zona {ZONA})", flush=True)
    ThreadingHTTPServer(("0.0.0.0", PORTA), Acervo).serve_forever()
