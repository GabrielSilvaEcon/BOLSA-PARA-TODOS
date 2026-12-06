"""Aprender · AJUSTES do banco de perguntas feitos pela administração (etapa 2 do painel).

A administração pode, sem esperar um deploy, ajustar de uma pergunta: o texto, a explicação, as fontes e a data de conferência; e cadastrar
fontes novas. NUNCA muda alternativas nem resposta certa (isso muda a correção e o progresso das pessoas). O conteúdo original continua no código:
cada ajuste fica numa tabela, é aplicado por cima na memória e pode ser desfeito ("voltar ao original"). Sem as tabelas (migração 008), nada quebra:
o Aprender usa o conteúdo original.
"""
from __future__ import annotations

import datetime as _dt
import json
import re
import threading
import time

import banco
import edu_conteudo as E
import jornada as JO
import jornada_conteudo as J

TTL_S = 30.0
CAMPOS = ("pergunta", "explicacao", "fonte", "validado")
MAX_PERGUNTA, MAX_EXPLICACAO, MAX_FONTES, MAX_HISTORICO = 400, 700, 8, 10
_RE_CHAVE = re.compile(r"^[a-z0-9_]{3,40}$")

_trava = threading.RLock()
_ORIG: dict[str, dict] = {}          # id -> valores originais (do código), guardados antes do primeiro ajuste
_APLICADOS: set[str] = set()         # ids que hoje têm ajuste aplicado na memória
_FONTES_NOVAS: set[str] = set()      # chaves de fontes cadastradas pela administração
_estado = {"quando": 0.0, "ident": None}


class ErroAjuste(ValueError):
    """Dado recusado (a mensagem é mostrada ao administrador)."""


def _agora() -> str:
    return _dt.datetime.now(_dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.%f")[:-3] + "Z"


def _lista_fonte(v) -> list[str]:
    if not v:
        return []
    return [str(x) for x in v] if isinstance(v, (list, tuple)) else [str(v)]


def _snap(ex: dict) -> dict:
    return {"pergunta": ex.get("pergunta") or "", "explicacao": ex.get("explicacao") or "", "fonte": _lista_fonte(ex.get("fonte")),
            "validado": ex.get("validado") or ""}


def _guardar_original(ex: dict) -> dict:
    return _ORIG.setdefault(ex["id"], _snap(ex))


def _escrever(ex: dict, v: dict) -> None:
    ex["pergunta"], ex["explicacao"] = v["pergunta"], v["explicacao"]
    if v["fonte"]:
        ex["fonte"] = list(v["fonte"])
    else:
        ex.pop("fonte", None)
    if v["validado"]:
        ex["validado"] = v["validado"]
    else:
        ex.pop("validado", None)


def _linhas(tabela: str) -> list[dict]:
    return banco._selecionar_todos(tabela, ordem=banco.COLUNAS[tabela][0])


def recarregar() -> bool:
    """Lê as tabelas e aplica os ajustes na memória (e desfaz os que foram apagados). Devolve False se as tabelas não existem/falharam (não quebra nada)."""
    with _trava:
        _estado["quando"], _estado["ident"] = time.monotonic(), banco.ident_bd()
        try:
            ajustes = {r["id"]: r for r in _linhas("apr_ajustes")}
            fontes = _linhas("apr_fontes")
        except Exception:
            ajustes, fontes = {}, []
            ok = False
        else:
            ok = True
        for f in fontes:                                           # fontes cadastradas entram no catálogo (nunca trocam uma original)
            if f["chave"] not in E.FONTES or f["chave"] in _FONTES_NOVAS:
                E.FONTES[f["chave"]] = (f["titulo"], f["url"])
                _FONTES_NOVAS.add(f["chave"])
        for pid in list(_APLICADOS - set(ajustes)):                # ajuste apagado: volta ao original
            ex = J.EX_POR_ID.get(pid)
            if ex and pid in _ORIG:
                _escrever(ex, _ORIG[pid])
            _APLICADOS.discard(pid)
        for pid, r in ajustes.items():
            ex = J.EX_POR_ID.get(pid)
            if not ex:
                continue
            base = _guardar_original(ex)
            v = dict(base)
            if r.get("pergunta"):
                v["pergunta"] = r["pergunta"]
            if r.get("explicacao"):
                v["explicacao"] = r["explicacao"]
            if r.get("fonte") is not None:
                try:
                    v["fonte"] = _lista_fonte(json.loads(r["fonte"]))
                except ValueError:
                    pass
            if r.get("validado") is not None:
                v["validado"] = r["validado"]
            _escrever(ex, v)
            _APLICADOS.add(pid)
        return ok


def atualizar_se_vencido() -> None:
    """Chamada barata no começo das rotas do Aprender e do painel: relê o banco no máximo a cada TTL_S segundos."""
    if time.monotonic() - _estado["quando"] > TTL_S or _estado["ident"] != banco.ident_bd():
        recarregar()


def ids_editados() -> set[str]:
    return set(_APLICADOS)


# ------------------------------------------------------------------ leitura
def _ex(pid: str) -> dict:
    ex = J.EX_POR_ID.get(pid)
    if not ex:
        raise KeyError(pid)
    return ex


def catalogo_fontes() -> list[dict]:
    return [{"chave": k, "titulo": t, "url": u, "nova": k in _FONTES_NOVAS} for k, (t, u) in sorted(E.FONTES.items(), key=lambda kv: kv[1][0].lower())]


def detalhe(pid: str) -> dict:
    atualizar_se_vencido()
    ex = _ex(pid)
    base = _ORIG.get(pid) or _snap(ex)
    hist = []
    if pid in _APLICADOS:
        try:
            r = banco._selecionar("apr_ajustes", {"id": pid}, limite=1)
            hist = json.loads(r[0].get("historico") or "[]") if r else []
        except Exception:
            hist = []
    return {"id": pid, "tipo": ex.get("tipo"), "licao": ex.get("licao"), "atual": _snap(ex), "original": base, "editada": pid in _APLICADOS,
            "alternativas": [str(o) for o in ex.get("opcoes") or ex.get("itens") or []] or [f"{a} → {b}" for a, b in ex.get("pares") or []],
            "certa": JO.resposta_certa_texto(ex), "historico": hist[:MAX_HISTORICO]}


# ------------------------------------------------------------------ escrita
def _norm(t: str) -> str:
    return re.sub(r"\s+", " ", str(t or "")).strip().lower()


def validar(pid: str, campos: dict) -> dict:
    """Confere o ajuste proposto e devolve os valores finais. Levanta ErroAjuste com a mensagem para a pessoa."""
    ex = _ex(pid)
    atual = _snap(ex)
    v = dict(atual)
    if campos.get("pergunta") is not None:
        t = re.sub(r"[ \t]+", " ", str(campos["pergunta"])).strip()
        if not t or len(t) > MAX_PERGUNTA:
            raise ErroAjuste(f"A pergunta precisa ter entre 1 e {MAX_PERGUNTA} letras.")
        if "___" in atual["pergunta"] and "___" not in t:
            raise ErroAjuste("Esta pergunta tem um espaço a preencher: mantenha o '___' no texto.")
        if "___" not in atual["pergunta"] and "___" in t:
            raise ErroAjuste("Esta pergunta não tem espaço a preencher: tire o '___'.")
        if str(ex.get("licao") or "").startswith("lb_") and re.search(r"\d", t):
            raise ErroAjuste("Nas lições de iniciante a pergunta não pode ter números (regra do Aprender).")
        outras = {_norm(o["pergunta"]) for i, o in J.EX_POR_ID.items() if i != pid}
        if _norm(t) in outras:
            raise ErroAjuste("Já existe outra pergunta com esse texto.")
        v["pergunta"] = t
    if campos.get("explicacao") is not None:
        t = re.sub(r"[ \t]+", " ", str(campos["explicacao"])).strip()
        if len(t) > MAX_EXPLICACAO:
            raise ErroAjuste(f"A explicação pode ter até {MAX_EXPLICACAO} letras.")
        v["explicacao"] = t
    if campos.get("fonte") is not None:
        ch = _lista_fonte(campos["fonte"])
        if len(ch) > MAX_FONTES or len(set(ch)) != len(ch):
            raise ErroAjuste(f"Use de 0 a {MAX_FONTES} fontes, sem repetir.")
        for c in ch:
            if c not in E.FONTES or not str(E.FONTES[c][1]).startswith("https://"):
                raise ErroAjuste(f"A fonte '{c}' não existe no catálogo (cadastre-a antes).")
        v["fonte"] = ch
    if campos.get("validado") is not None:
        d = str(campos["validado"]).strip()
        if d:
            try:
                dd = _dt.date.fromisoformat(d)
            except ValueError:
                raise ErroAjuste("A data de conferência precisa estar no formato AAAA-MM-DD.") from None
            if dd > _dt.date.today():
                raise ErroAjuste("A data de conferência não pode estar no futuro.")
        v["validado"] = d
    if v["fonte"] and not v["validado"]:
        raise ErroAjuste("Quem tem fonte precisa da data de conferência.")
    return v


def salvar(pid: str, campos: dict, por_h: str) -> dict:
    """Valida e grava o ajuste (cria ou atualiza), guarda o estado anterior no histórico e aplica na hora."""
    atualizar_se_vencido()
    ex = _ex(pid)
    v = validar(pid, campos)
    antes = _snap(ex)
    if v == antes:
        raise ErroAjuste("Nada mudou.")
    quando = _agora()
    linha = {"pergunta": v["pergunta"], "explicacao": v["explicacao"], "fonte": json.dumps(v["fonte"], ensure_ascii=False), "validado": v["validado"],
             "por_h": por_h, "em": quando}
    try:
        atual = banco._selecionar("apr_ajustes", {"id": pid}, limite=1)
        hist = json.loads(atual[0].get("historico") or "[]") if atual else []
        hist = ([{"em": quando, "antes": antes}] + hist)[:MAX_HISTORICO]
        linha["historico"] = json.dumps(hist, ensure_ascii=False)
        if atual:
            banco._atualizar("apr_ajustes", {"id": pid}, linha)
        else:
            banco._inserir("apr_ajustes", {"id": pid, **linha})
    except banco.ErroBanco as e:
        raise ErroAjuste("Não foi possível gravar (o banco ainda não recebeu a migração 008?).") from e
    recarregar()
    return detalhe(pid)


def voltar_ao_original(pid: str) -> dict:
    _ex(pid)
    try:
        banco._apagar("apr_ajustes", {"id": pid})
    except banco.ErroBanco as e:
        raise ErroAjuste("Não foi possível gravar (o banco ainda não recebeu a migração 008?).") from e
    recarregar()
    return detalhe(pid)


def cadastrar_fonte(chave: str, titulo: str, url: str, por_h: str) -> dict:
    atualizar_se_vencido()
    chave, titulo, url = str(chave or "").strip(), re.sub(r"\s+", " ", str(titulo or "")).strip(), str(url or "").strip()
    if not _RE_CHAVE.match(chave):
        raise ErroAjuste("A chave precisa ter de 3 a 40 letras minúsculas, números ou _.")
    if chave in E.FONTES:
        raise ErroAjuste("Já existe uma fonte com essa chave.")
    if not titulo or len(titulo) > 160:
        raise ErroAjuste("O título precisa ter de 1 a 160 letras.")
    if not re.match(r"^https://[^\s/]+\.[^\s/]+(/\S*)?$", url) or len(url) > 500:
        raise ErroAjuste("O link precisa começar com https:// e ser um endereço completo.")
    try:
        banco._inserir("apr_fontes", {"chave": chave, "titulo": titulo, "url": url, "por_h": por_h, "em": _agora()})
    except banco.Duplicado as e:
        raise ErroAjuste("Já existe uma fonte com essa chave.") from e
    except banco.ErroBanco as e:
        raise ErroAjuste("Não foi possível gravar (o banco ainda não recebeu a migração 008?).") from e
    recarregar()
    return {"chave": chave, "titulo": titulo, "url": url}
