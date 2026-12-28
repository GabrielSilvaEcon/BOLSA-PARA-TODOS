"""Cópia de segurança diária do banco, cifrada e PROVADA: depois de guardar, baixa de volta, abre, recoloca num banco vazio e compara linha por linha.

Fica num espaço PRIVADO do próprio Supabase (balde `copias`), sem serviço novo nem custo. Nunca vira arquivo público: o repositório é aberto e os dados são de
jogadores, inclusive adolescentes. O que isto cobre: linha apagada ou estragada, erro nosso, tabela perdida. O que NÃO cobre: a perda do projeto inteiro do
Supabase, porque a cópia mora nele. As senhas do login (Supabase Auth) não saem por aqui: numa recuperação total, a pessoa entra com o mesmo e-mail ou Google.

Chave: BPT_BACKUP_CHAVE, se existir; senão, derivada da chave secreta do servidor. Trocou a chave secreta do Supabase? As cópias antigas só abrem com a antiga.

  python copia_banco.py                                 copia, prova, confere a proteção das tabelas e apaga as velhas (é o que roda todo dia)
  python copia_banco.py abrir 2026-12-28 saida.db       baixa uma cópia e monta um banco SQLite novo para consulta
  python copia_banco.py recolocar 2026-12-28 tb1,tb2    devolve ao banco só as linhas que SUMIRAM dessas tabelas (nunca muda nem apaga as que existem)"""
from __future__ import annotations

import base64
import gzip
import hashlib
import json
import os
import sqlite3
import sys
import tempfile
from datetime import date, timedelta
from pathlib import Path

import backup_seg as BS
import banco
import seguranca as seg

BALDE = "copias"
DIAS = 30                                                        # prazo dito na Política de Privacidade: mudou aqui, mude lá
FORA = ("sessoes", "tokens", "tentativas", "wg_trava")          # vivem pouco e não servem numa recuperação
SEM = {"contas": ("senha_hash",)}                                # senha, nem embaralhada
MARCA = b"THC1"


def chave() -> str:
    k = os.environ.get("BPT_BACKUP_CHAVE", "").strip()
    if k:
        return k
    sb = banco._supabase()
    if not sb:
        raise BS.ErroBackup("sem chave para a cópia")
    from cryptography.hazmat.primitives import hashes
    from cryptography.hazmat.primitives.kdf.hkdf import HKDF
    return base64.urlsafe_b64encode(HKDF(algorithm=hashes.SHA256(), length=32, salt=b"tickerhunters", info=b"copia do banco v1").derive(sb[1].encode())).decode()


def tabelas() -> list[str]:
    return [t for t in banco.TABELAS if t not in FORA]


LOTES = (500, 100, 20, 4, 1)                                       # linhas por pedido: há linhas com gráficos inteiros, e mil delas não chegam a tempo
ESPERA_S = 60


def ler_tabela(t: str, cols: list[str]) -> list[dict]:
    """A tabela inteira, em partes. Parte que não chega a tempo é pedida de novo, menor. Falha até a menor = erro: nunca uma cópia pela metade."""
    pk, out, ult, i = banco.COLUNAS[t][0], [], None, 0
    while True:
        try:
            pag = banco._selecionar(t, None if ult is None else {pk: ("gt", ult)}, cols, ordem=pk, limite=LOTES[i])
        except banco.ErroBanco as e:
            if "404" in str(e) or i == len(LOTES) - 1:
                raise
            i += 1
            continue
        if not pag:
            return out
        if ult is not None and pag[0][pk] == ult:
            raise BS.ErroBackup(f"a leitura da tabela {t} não avança")
        out += [r for r in pag if not (t == "config_sistema" and str(r["id"]).startswith("cache|"))]      # o que o servidor refaz sozinho
        ult = pag[-1][pk]


def ler_tudo() -> dict[str, list[dict]]:
    out = {}
    for t in tabelas():
        cols = [c for c in banco.COLUNAS[t] if c not in SEM.get(t, ())]
        try:
            out[t] = ler_tabela(t, cols)
        except banco.ErroBanco as e:
            if "404" not in str(e):                              # tabela que ainda não foi criada neste banco
                raise
    return out


def empacotar(dados: dict, k: str) -> bytes:
    bruto = json.dumps({"em": seg.iso(), "tabelas": dados}, ensure_ascii=False, default=str, separators=(",", ":")).encode()
    return MARCA + BS.cifrar(gzip.compress(bruto, 6), k)


def abrir(pacote: bytes, k: str) -> dict:
    if not pacote.startswith(MARCA):
        raise BS.ErroBackup("isto não é uma cópia do jogo")
    return json.loads(gzip.decompress(BS.decifrar(pacote[len(MARCA):], k)))


def _texto(v):
    return json.dumps(v, ensure_ascii=False, sort_keys=True) if isinstance(v, (dict, list)) else v


def montar(dados: dict, destino: str | Path) -> dict[str, int]:
    """Banco SQLite NOVO com as mesmas tabelas e tudo o que veio na cópia. Devolve as linhas de cada uma."""
    if Path(destino).exists():
        raise BS.ErroBackup("o destino já existe; escolha outro nome")
    con = sqlite3.connect(destino)
    try:
        con.execute("pragma foreign_keys = off")
        for s in banco._ddl("sqlite"):
            if s.lstrip().lower().startswith("create table"):
                con.execute(s)
        for t, linhas in dados["tabelas"].items():
            banco._conferir(t)
            for l in linhas:
                cols = [c for c in banco.COLUNAS[t] if c in l]
                con.execute(f"insert into {t} ({','.join(cols)}) values ({','.join('?' * len(cols))})", [_texto(l[c]) for c in cols])      # nomes vêm do esquema
        con.commit()
        if con.execute("pragma integrity_check").fetchone()[0] != "ok":
            raise BS.ErroBackup("o banco restaurado falhou na verificação")
        return {t: con.execute(f"select count(*) from {t}").fetchone()[0] for t in dados["tabelas"]}
    finally:
        con.close()


def _igual(v):
    """O Supabase escreve 100 e o banco de prova devolve 100.0: é o mesmo número."""
    return int(v) if isinstance(v, float) and v.is_integer() else _texto(v)


def marca_de(linhas: list[dict]) -> str:
    """Impressão digital de uma tabela, sem depender da ordem das linhas."""
    return hashlib.sha256("\n".join(sorted(json.dumps({k: _igual(v) for k, v in l.items()}, ensure_ascii=False, sort_keys=True, default=str) for l in linhas)).encode()).hexdigest()


def provar(pacote: bytes, k: str, origem: dict) -> dict[str, int]:
    """Abre o pacote, recoloca num banco vazio e compara com o que foi lido. Qualquer diferença é erro."""
    d = abrir(pacote, k)
    with tempfile.TemporaryDirectory() as p:
        cam = Path(p) / "prova.db"
        n = montar(d, cam)
        con = sqlite3.connect(cam)
        con.row_factory = sqlite3.Row
        try:
            for t, linhas in origem.items():
                cols = [c for c in banco.COLUNAS[t] if c not in SEM.get(t, ())]
                volta = [dict(r) for r in con.execute(f"select {','.join(cols)} from {t}")]
                if n.get(t) != len(linhas) or marca_de(volta) != marca_de([{c: l.get(c) for c in cols} for l in linhas]):
                    raise BS.ErroBackup(f"a cópia da tabela {t} não confere")
        finally:
            con.close()
    return n


# ------------------------------------------------------------------ o balde privado
class Balde:
    def __init__(self):
        sb = banco._supabase()
        if not sb:
            raise BS.ErroBackup("Supabase não configurado")
        self.url, self.cab = f"{sb[0]}/storage/v1", {"apikey": sb[1], "Authorization": f"Bearer {sb[1]}"}

    def _pedir(self, metodo: str, caminho: str, ok=(200,), **k):
        import requests
        r = requests.request(metodo, self.url + caminho, headers={**self.cab, **k.pop("cab", {})}, timeout=120, **k)
        if r.status_code not in ok:
            raise BS.ErroBackup(f"armazenamento respondeu {r.status_code}")
        return r

    def preparar(self) -> None:
        r = self._pedir("GET", f"/bucket/{BALDE}", ok=(200, 400, 404))
        if r.status_code != 200:
            self._pedir("POST", "/bucket", json={"id": BALDE, "name": BALDE, "public": False})
            r = self._pedir("GET", f"/bucket/{BALDE}")
        if r.json().get("public") is not False:
            raise BS.ErroBackup("o espaço das cópias está público: nada foi enviado")

    def guardar(self, nome: str, dados: bytes) -> None:
        self._pedir("POST", f"/object/{BALDE}/{nome}", data=dados, cab={"Content-Type": "application/octet-stream", "x-upsert": "true"})

    def baixar(self, nome: str) -> bytes:
        return self._pedir("GET", f"/object/authenticated/{BALDE}/{nome}").content

    def nomes(self) -> list[str]:
        return [x["name"] for x in self._pedir("POST", f"/object/list/{BALDE}", json={"prefix": "", "limit": 1000}).json()]

    def apagar(self, nomes: list[str]) -> None:
        if nomes:
            self._pedir("DELETE", f"/object/{BALDE}", json={"prefixes": nomes})


def velhas(nomes: list[str], hoje: date) -> list[str]:
    """Ficam os últimos 30 dias. O que não tem nome de cópia nunca é apagado."""
    out = []
    for n in nomes:
        try:
            d = date.fromisoformat(n.removesuffix(".thc"))
        except ValueError:
            continue
        if n.endswith(".thc") and (hoje - d).days >= DIAS:
            out.append(n)
    return out


def tabelas_abertas(chave_publica: str) -> list[str]:
    """Pergunta cada tabela com a chave PÚBLICA (a que vai dentro do app). Só leitura de uma linha. Devolve as que responderam com dados: deveria ser nenhuma."""
    import requests
    url = banco._supabase()[0]
    out = []
    for t in banco.TABELAS:
        r = requests.get(f"{url}/rest/v1/{t}", params={"select": banco.COLUNAS[t][0], "limit": 1}, headers={"apikey": chave_publica, "Authorization": f"Bearer {chave_publica}"}, timeout=20)
        if r.status_code == 200 and r.json():
            out.append(t)
    return out


def rodar(balde=None, hoje: date | None = None) -> dict:
    balde, hoje, k = balde or Balde(), hoje or date.today(), chave()
    balde.preparar()
    dados = ler_tudo()
    if not dados.get("contas"):
        raise BS.ErroBackup("nenhuma conta lida: a cópia seria vazia")
    nome = f"{hoje.isoformat()}.thc"
    pacote = empacotar(dados, k)
    balde.guardar(nome, pacote)
    volta = balde.baixar(nome)
    if BS.impressao(volta) != BS.impressao(pacote):
        raise BS.ErroBackup("a cópia guardada não é igual à enviada")
    n = provar(volta, k, dados)
    apagar = velhas(balde.nomes(), hoje)
    balde.apagar(apagar)
    r = {"em": seg.iso(), "tabelas": len(n), "linhas": sum(n.values()), "kb": round(len(pacote) / 1024), "apagadas": len(apagar)}
    banco.cfg_gravar("copia_seguranca", r)
    return r


def recolocar(dados: dict, nomes: list[str]) -> dict[str, int]:
    """Só insere o que falta. Linha que existe fica como está, mesmo diferente da cópia. Quem excluiu a conta depois da cópia NÃO volta."""
    sairam = {r["ator_id"] for r in banco._selecionar_todos("auditoria", {"acao": "conta.excluida"}, ["id", "ator_id"])}
    marcas = {m for c in dados["tabelas"].get("contas", []) if c["id"] in sairam for m in (c["id"], c["email"], banco._h_conta(c["email"]))}
    out = {}
    for t in nomes:
        if t not in dados["tabelas"]:
            raise BS.ErroBackup(f"a cópia não tem a tabela {t}")
        n = 0
        for l in dados["tabelas"][t]:
            if marcas and any(m in json.dumps(l, ensure_ascii=False, default=str) for m in marcas):
                continue
            try:
                banco._inserir(t, l)
                n += 1
            except banco.Duplicado:
                pass
        out[t] = n
    return out


def main(a: list[str]) -> int:
    if a[:1] == ["abrir"] and len(a) == 3:
        n = montar(abrir(Balde().baixar(date.fromisoformat(a[1]).isoformat() + ".thc"), chave()), a[2])
        print(f"Aberta: {len(n)} tabelas, {sum(n.values())} linhas em {a[2]}")
        return 0
    if a[:1] == ["recolocar"] and len(a) == 3:
        print("Linhas devolvidas:", recolocar(abrir(Balde().baixar(date.fromisoformat(a[1]).isoformat() + ".thc"), chave()), a[2].split(",")))
        return 0
    if a:
        print(__doc__)
        return 2
    # o registro do GitHub é público: só totais, nenhum dado
    banco.TIMEOUT_REST = (10, ESPERA_S)                              # só neste robô; no jogo ninguém espera tanto
    aberto = conferir_protecao()                                     # antes da cópia: uma falha não esconde a outra
    r = rodar()
    print(f"Cópia guardada e provada: {r['tabelas']} tabelas, {r['linhas']} linhas, {r['kb']} KB.")
    return aberto


def conferir_protecao() -> int:
    pub = os.environ.get("SUPABASE_PUBLISHABLE_KEY", "").strip()
    if not pub:
        print("Proteção das tabelas: NÃO conferida (falta a chave pública).")
        return 0
    ab = tabelas_abertas(pub)
    banco.cfg_gravar("tabelas_abertas", {"em": seg.iso(), "n": len(ab), "quais": ab})
    if ab:
        print(f"ATENÇÃO: {len(ab)} tabela(s) aberta(s) para a chave pública. Os nomes estão na Central de segurança.")
        return 1
    print(f"Proteção das tabelas: as {len(banco.TABELAS)} estão fechadas para a chave pública.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
