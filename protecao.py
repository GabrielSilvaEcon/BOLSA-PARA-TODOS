"""Proteção de quem tem 16 ou 17 anos e a Área do Responsável (regras no servidor; a tela só mostra).

Dos 16 aos 17 anos a conta começa com tudo o que permite contato com outras pessoas DESLIGADO: conversar com amigos, conversar no clã e pedir ou
receber amizade; e comprar com dinheiro. Ela também não aparece na busca e o perfil só abre para amigos. Quem não respondeu a idade é tratado do mesmo jeito.
O responsável cria um PIN (guardado só como código cifrado) e decide o que liberar e quantos minutos por dia. O PIN não prova que quem o criou é
adulto: por isso o que é liberado por padrão é o mínimo, e a conta sempre mostra que a supervisão está ligada.
Documentos em monitor_estado: "protecao" {pin, lib, limite_min, erros, trava} e "uso_dia" {dias: {dia: segundos}, ult}. Tempo só é contado na conta protegida."""
from __future__ import annotations

import re
import time
from datetime import datetime, timedelta, timezone

import banco
import idade as ID
import seguranca as seg

CH, CH_USO = "protecao", "uso_dia"
LIBERACOES = {"amigos": "Pedidos de amizade", "conversas": "Conversas com amigos", "cla": "Conversas do clã", "compras": "Compras com dinheiro"}
LIMITES = (0, 30, 60, 90, 120, 180)              # minutos por dia; 0 = sem limite
ERROS_MAX, TRAVA_S = 5, 15 * 60
BATIDA_MAX_S = 6 * 60                            # o app avisa a cada 5 min: um intervalo maior é app fechado e não conta
DIAS_USO = 14
SEM_RESPOSTA_PROTEGE = True                      # os testes antigos usam contas que nunca responderam a idade
MSG = {"amigos": "Pedidos de amizade estão desligados nesta conta. O responsável pode ligar em Configurações > Área do Responsável.",
       "conversas": "As conversas estão desligadas nesta conta. O responsável pode ligar em Configurações > Área do Responsável.",
       "cla": "As conversas do clã estão desligadas nesta conta. O responsável pode ligar em Configurações > Área do Responsável.",
       "compras": "As compras estão desligadas nesta conta. O responsável pode ligar em Configurações > Área do Responsável."}
MSG_OUTRO = "Este jogador não recebe mensagens."
MSG_TEMPO = "O tempo de jogo de hoje acabou. Volte amanhã!"


class ErroProtecao(ValueError):
    """Ação recusada (mensagem pronta para a tela)."""


def _hoje():
    return datetime.now(timezone(timedelta(hours=-3))).date()


_CACHE: dict[str, tuple[float, str]] = {}
_CACHE_S = {"adulto": 3600, "protegido": 60, "menor": 60, "falta": 5}


def faixa(email: str) -> str:
    """"adulto", "protegido" (16 ou 17), "menor" (ainda não pode jogar) ou "falta" (não respondeu). Guardada um pouco na memória: é lida a cada pedido."""
    e = seg.normalizar_email(email)
    k = f"{banco.ident_bd()}|{e}"
    c, t = _CACHE.get(k), time.monotonic()
    if c and t - c[0] < _CACHE_S[c[1]]:
        return c[1]
    s = ID.situacao(banco.sis_estado_ler(e, "idade"), _hoje())
    f = ("protegido" if s.get("protegido") else "adulto") if s["idade"] == "ok" else s["idade"]
    if len(_CACHE) > 20000:
        _CACHE.clear()
    _CACHE[k] = (t, f)
    return f


def esquecer(email: str) -> None:
    _CACHE.pop(f"{banco.ident_bd()}|{seg.normalizar_email(email)}", None)


def protegida(email: str) -> bool:
    f = faixa(email)
    return f != "adulto" and (f != "falta" or SEM_RESPOSTA_PROTEGE)


def _lib(doc: dict) -> dict:
    l = doc.get("lib") or {}
    return {k: bool(l.get(k)) for k in LIBERACOES}


def pode(email: str, o_que: str) -> bool:
    return not protegida(email) or _lib(banco.sis_estado_ler(email, CH))[o_que]


def privacidade(email: str, pv: dict) -> dict:
    """A privacidade que vale: na conta protegida, no máximo os amigos veem o perfil, e pedidos só com liberação."""
    if not protegida(email):
        return pv
    return {**pv, "visivel": "ninguem" if pv.get("visivel") == "ninguem" else "amigos", "pedidos": pv.get("pedidos") if pode(email, "amigos") else "ninguem"}


# ------------------------------------------------------------------ tempo de uso
def _uso(email: str) -> dict:
    d = banco.sis_estado_ler(email, CH_USO) or {}
    return {"dias": {k: int(v) for k, v in (d.get("dias") or {}).items()}, "ult": float(d.get("ult") or 0)}


def bater(email: str, agora: float | None = None) -> dict:
    """O app está aberto em primeiro plano. Soma o tempo desde o último aviso (medido aqui, não no aparelho)."""
    agora = time.time() if agora is None else agora
    if not protegida(email):
        return {"protegido": False}
    u, dia = _uso(email), _hoje().isoformat()
    passou = agora - u["ult"]
    if 0 < passou <= BATIDA_MAX_S:
        u["dias"][dia] = u["dias"].get(dia, 0) + int(passou)
    dias = dict(sorted(u["dias"].items())[-DIAS_USO:])
    banco.sis_estado_gravar(email, CH_USO, {"dias": dias, "ult": agora})
    return resumo(email)


def tempo_acabou(email: str) -> bool:
    if not protegida(email):
        return False
    lim = int((banco.sis_estado_ler(email, CH) or {}).get("limite_min") or 0)
    return bool(lim) and _uso(email)["dias"].get(_hoje().isoformat(), 0) >= lim * 60


def resumo(email: str) -> dict:
    """O que a própria conta vê: se é protegida, se há supervisão ativa e o que está ligado."""
    if not protegida(email):
        return {"protegido": False}
    d = banco.sis_estado_ler(email, CH) or {}
    lim, hoje = int(d.get("limite_min") or 0), _uso(email)["dias"].get(_hoje().isoformat(), 0)
    return {"protegido": True, "supervisao": bool(d.get("pin")), "lib": _lib(d), "limite_min": lim, "hoje_min": hoje // 60, "acabou": bool(lim) and hoje >= lim * 60}


# ------------------------------------------------------------------ Área do Responsável
def _pin_ok(pin) -> str:
    p = str(pin or "")
    if not re.fullmatch(r"\d{4,6}", p):
        raise ErroProtecao("O PIN precisa ter de 4 a 6 números.")
    if len(set(p)) == 1 or p in "0123456789" or p in "9876543210":
        raise ErroProtecao("Escolha um PIN mais difícil de adivinhar.")
    return p


def criar(email: str, pin: str) -> dict:
    if faixa(email) != "protegido":
        raise ErroProtecao("A Área do Responsável é para contas de 16 e 17 anos.")
    d = banco.sis_estado_ler(email, CH) or {}
    if d.get("pin"):
        raise ErroProtecao("Esta conta já tem um PIN do responsável.")
    banco.sis_estado_gravar(email, CH, {**d, "pin": seg.hash_senha(_pin_ok(pin)), "erros": 0, "trava": 0})
    return painel(email, pin)


def _conferir(email: str, pin: str, agora: float | None = None) -> dict:
    agora = time.time() if agora is None else agora
    d = banco.sis_estado_ler(email, CH) or {}
    if not d.get("pin"):
        raise ErroProtecao("Crie o PIN do responsável primeiro.")
    if agora < float(d.get("trava") or 0):
        raise ErroProtecao("Muitas tentativas. Espere 15 minutos.")
    if not seg.verificar_senha(str(pin or ""), d["pin"]):
        erros = int(d.get("erros") or 0) + 1
        fim = erros >= ERROS_MAX
        banco.sis_estado_gravar(email, CH, {**d, "erros": 0 if fim else erros, "trava": agora + TRAVA_S if fim else 0})
        raise ErroProtecao("Muitas tentativas. Espere 15 minutos." if fim else "PIN errado.")
    if d.get("erros"):
        d = {**d, "erros": 0, "trava": 0}
        banco.sis_estado_gravar(email, CH, d)
    return d


def contatos(email: str) -> list[dict]:
    """Com quem a conta tem amizade: nome, se é maior de idade e quando foi a última conversa. O que foi escrito não aparece."""
    import amigos as AM
    import perfis as PF
    eu = banco._h_conta(email)
    mapa = banco.sis_perfis_por_hash()
    ult: dict[str, str] = {}
    for campo, outro in (("para_h", "de_h"), ("de_h", "para_h")):
        for r in banco._selecionar("msg_mensagens", {campo: eu, "removida": 0}, [outro, "criado_em"], ordem="criado_em", desc=True, limite=1000):
            ult[r[outro]] = max(ult.get(r[outro], ""), r["criado_em"])
    out = []
    for h, r in AM.relacoes(banco._cfg_prefixo(f"amz|{eu}|"), f"amz|{eu}|").items():
        if r["estado"] == AM.AMIGOS and h in mapa:
            p = PF.sanear(mapa[h][1])
            out.append({"h": h, "nome": p["nome"] or p["usuario"] or "Jogador", "adulto": faixa(mapa[h][0]) == "adulto", "ultima": ult.get(h, "")[:10]})
    return sorted(out, key=lambda x: (not x["adulto"], x["nome"].lower()))


def painel(email: str, pin: str) -> dict:
    """Tudo o que o responsável vê e pode mudar (pede o PIN)."""
    d = _conferir(email, pin)
    dias = _uso(email)["dias"]
    hoje = _hoje()
    return {**resumo(email), "limites": list(LIMITES), "contatos": contatos(email),
            "uso": [{"dia": (hoje - timedelta(days=i)).isoformat(), "min": dias.get((hoje - timedelta(days=i)).isoformat(), 0) // 60} for i in range(6, -1, -1)],
            "limite_min": int(d.get("limite_min") or 0)}


def salvar(email: str, pin: str, lib: dict, limite_min: int) -> dict:
    d = _conferir(email, pin)
    if limite_min not in LIMITES:
        raise ErroProtecao("Limite de tempo inválido.")
    banco.sis_estado_gravar(email, CH, {**d, "lib": _lib({"lib": lib}), "limite_min": int(limite_min)})
    return painel(email, pin)


def trocar_pin(email: str, pin: str, novo: str) -> None:
    d = _conferir(email, pin)
    banco.sis_estado_gravar(email, CH, {**d, "pin": seg.hash_senha(_pin_ok(novo))})


def zerar_pin(email: str) -> None:
    """Só a administração (o responsável esqueceu o PIN e escreveu para o suporte). Volta ao mais protegido: tudo desligado."""
    d = banco.sis_estado_ler(email, CH) or {}
    banco.sis_estado_gravar(email, CH, {"limite_min": int(d.get("limite_min") or 0)})
