"""Compras com dinheiro pela Google Play: pacotes de TC e o Passe Premium.

Quem cobra é a Google Play; o app só mostra a janela dela e manda para cá o código da compra. Aqui o servidor pergunta ao Google se aquele código foi
pago, se é deste app e desta conta, entrega uma vez só e só então avisa ao Google que entregou. Compra não entregue em 3 dias é devolvida pelo
próprio Google. Reembolso feito na loja é conferido aqui de tempos em tempos e tira o que ainda houver.
O que se vende é aparência (TC só compra visual; o Passe Premium só dá visual e TC). Nada aqui muda uma partida.

A venda só abre com as DUAS coisas: a conta de serviço (google_conta) e VENDA_LIGADA=sim no Render.
Documentos: config_sistema "play|<código cifrado>" {conta, produto, ordem, em, estado, tc, temp, teste}; ficam depois da exclusão da conta sem nome nem
e-mail (comprovante). "compras_rs" em monitor_estado: a lista da própria pessoa."""
from __future__ import annotations

import hashlib
import os
import threading
import time
from urllib.parse import quote

import banco
import google_conta as G
import tickercoins as TC

PACOTE = "com.tickerhunters.tickerhunters"
BASE = f"https://androidpublisher.googleapis.com/androidpublisher/v3/applications/{PACOTE}/purchases"
ESCOPO = "https://www.googleapis.com/auth/androidpublisher"
PASSE = "passe_premium"
PRODUTOS: dict[str, dict] = {**{f"tc_{p['tc']}": {"tc": p["tc"], "reais": p["reais"]} for p in TC.PACOTES}, PASSE: {"tc": 0, "reais": None}}
CH = "compras_rs"
REEMBOLSOS_CADA_S = 6 * 3600
REEMBOLSOS_DIAS = 29                                          # o Google só guarda os últimos 30
_REEMB = {"t": 0.0}

MSG_FECHADA = "A venda ainda não está aberta."
MSG_PENDENTE = "Pagamento em análise. Assim que a Google Play confirmar, o jogo entrega sozinho."
MSG_DEPOIS = "Não consegui confirmar agora. Sua compra está guardada e o jogo tenta de novo sozinho."
MSG_JA_TEM = "Você já tem o Passe Premium desta temporada. A Google Play devolve este valor sozinha em até 3 dias."


class ErroCompra(ValueError):
    """Compra recusada (mensagem pronta para a tela)."""


class CompraDepois(Exception):
    """Ainda não dá para entregar (pagamento em análise ou Google fora do ar): o app guarda e tenta de novo."""


def aberta() -> bool:
    return (os.environ.get("VENDA_LIGADA") or "").strip().lower() == "sim" and G.conta() is not None


def marca(conta_id: str) -> str:
    """Código que acompanha o pagamento no Google para provar de qual conta ele é. Não revela a conta."""
    return hashlib.sha256(f"play:{conta_id}".encode()).hexdigest()


def _sha(codigo: str) -> str:
    return hashlib.sha256(codigo.encode()).hexdigest()[:40]


def _url(produto: str, codigo: str, acao: str = "") -> str:
    return f"{BASE}/products/{quote(produto, safe='')}/tokens/{quote(codigo, safe='')}{acao}"


def iniciar(email: str, conta_id: str, produto: str, tem_passe: bool) -> dict:
    """Antes de abrir a janela da Google Play: esta conta pode comprar isto agora?"""
    import protecao as PT
    if produto not in PRODUTOS:
        raise ErroCompra("Produto não encontrado.")
    if not aberta():
        raise ErroCompra(MSG_FECHADA)
    if not PT.pode(email, "compras"):
        raise ErroCompra(PT.MSG["compras"])
    if produto == PASSE and tem_passe:
        raise ErroCompra("Você já tem o Passe Premium desta temporada.")
    return {"produto": produto, "marca": marca(conta_id)}


def _consultar(produto: str, codigo: str) -> dict:
    try:
        r = G.pedir("GET", _url(produto, codigo), ESCOPO)
    except G.SemGoogle as e:
        banco.registrar_erro("compras_play.consultar", str(e))
        raise CompraDepois(MSG_DEPOIS)
    if r.status_code in (400, 404, 410):                      # código inventado, de outro app ou vencido
        raise ErroCompra("A Google Play não reconheceu esta compra.")
    if r.status_code != 200:
        banco.registrar_erro("compras_play.consultar", f"HTTP {r.status_code}")
        raise CompraDepois(MSG_DEPOIS)
    return r.json()


def _consumir(produto: str, codigo: str) -> None:
    """Avisa ao Google que o item foi entregue (libera comprar de novo). Se falhar, a próxima confirmação avisa."""
    try:
        r = G.pedir("POST", _url(produto, codigo, ":consume"), ESCOPO)
        if r.status_code not in (200, 204):
            banco.registrar_erro("compras_play.consumir", f"HTTP {r.status_code}")
    except G.SemGoogle as e:
        banco.registrar_erro("compras_play.consumir", str(e))


def _anotar(email: str, linha: dict) -> None:
    d = banco.sis_estado_ler(email, CH) or {}
    itens = [x for x in d.get("itens") or [] if x.get("id") != linha["id"]] + [linha]
    banco.sis_estado_gravar(email, CH, {"itens": itens[-200:]})


def confirmar(email: str, conta_id: str, produto: str, codigo: str, tem_passe, liberar_passe, temporada: str) -> dict:
    """Entrega a compra `codigo` se o Google disser que foi paga por esta conta. Repetir não entrega de novo.
    Não confere a venda aberta nem a liberação do responsável: o que já foi pago é entregue."""
    if produto not in PRODUTOS or not 10 <= len(codigo or "") <= 2000:
        raise ErroCompra("Compra inválida.")
    sha, item = _sha(codigo), PRODUTOS[produto]
    feita = banco.cfg_ler(f"play|{sha}")
    if feita.get("estado") == "estornada":
        raise ErroCompra("Esta compra foi reembolsada.")
    d = _consultar(produto, codigo)
    if d.get("obfuscatedExternalAccountId") != marca(conta_id):
        raise ErroCompra("Esta compra é de outra conta do jogo.")
    if d.get("purchaseState") == 2:
        raise CompraDepois(MSG_PENDENTE)
    if d.get("purchaseState") != 0:
        raise ErroCompra("Esta compra foi cancelada.")
    if produto == PASSE and tem_passe() and feita.get("estado") != "entregue":
        raise ErroCompra(MSG_JA_TEM)
    if feita.get("estado") != "entregue":
        qtd = max(1, int(d.get("quantity") or 1)) if item["tc"] else 1
        tc = item["tc"] * qtd
        if tc:
            TC.creditar(conta_id, tc, "compra", f"Pacote de {tc} TC", f"play:{sha}", sha)
        else:
            liberar_passe()
        agora = banco.seg.iso()
        doc = {"conta": conta_id, "produto": produto, "ordem": str(d.get("orderId") or "")[:60], "em": agora, "estado": "entregue", "tc": tc,
               "temp": temporada, "teste": d.get("purchaseType") == 0}
        banco.cfg_gravar(f"play|{sha}", doc)
        _anotar(email, {"id": sha, **{k: doc[k] for k in ("produto", "ordem", "em", "estado", "tc", "temp")}})
        feita = doc
    if d.get("consumptionState") != 1:
        _consumir(produto, codigo)
    return {"produto": produto, "tc": int(feita.get("tc") or 0), "saldo": TC.saldo(conta_id)}


# ------------------------------------------------------------------ reembolsos feitos na Google Play
def _desfazer(sha: str, doc: dict, tirar_passe) -> None:
    """Tira o que a compra deu. TC já gasto não vira dívida: sai o que houver."""
    conta_id = doc.get("conta") or ""
    conta = banco.sis_conta_por_id(conta_id) if conta_id else None
    if conta and doc.get("tc"):
        for _ in range(3):
            tirar = min(max(0, TC.saldo_real(conta_id)), int(doc["tc"]))
            if not tirar:
                break
            try:
                TC.debitar(conta_id, tirar, "reembolso", "Reembolso da Google Play", f"play-volta:{sha}", sha)
                break
            except TC.SaldoInsuficiente:                      # gastou neste instante: refaz a conta
                continue
    elif conta and doc.get("produto") == PASSE:
        tirar_passe(conta["email"], conta_id, doc.get("temp") or "")
    banco.cfg_gravar(f"play|{sha}", {**doc, "estado": "estornada"})
    if conta:
        _anotar(conta["email"], {"id": sha, **{k: doc.get(k) for k in ("produto", "ordem", "em", "tc", "temp")}, "estado": "estornada"})


def conferir_reembolsos(tirar_passe, agora: float | None = None) -> int:
    """Pergunta ao Google o que foi reembolsado nos últimos dias e desfaz. Devolve quantas compras desfez."""
    agora = time.time() if agora is None else agora
    params, n = {"startTime": str(int((agora - REEMBOLSOS_DIAS * 86400) * 1000)), "maxResults": "1000"}, 0
    for _ in range(20):
        r = G.pedir("GET", f"{BASE}/voidedpurchases", ESCOPO, params=params)
        if r.status_code != 200:
            raise G.SemGoogle(f"HTTP {r.status_code}")
        d = r.json()
        for v in d.get("voidedPurchases") or []:
            sha = _sha(str(v.get("purchaseToken") or ""))
            doc = banco.cfg_ler(f"play|{sha}")
            if doc.get("estado") == "entregue":
                _desfazer(sha, doc, tirar_passe)
                n += 1
        prox = (d.get("tokenPagination") or {}).get("nextPageToken")
        if not prox:
            break
        params["token"] = prox
    return n


def conferir_de_vez_em_quando(tirar_passe) -> None:
    """Chamada quando alguém abre a Loja: no máximo uma conferência a cada 6 horas, em segundo plano."""
    if G.conta() is None or not aberta() or time.monotonic() - _REEMB["t"] < REEMBOLSOS_CADA_S and _REEMB["t"]:
        return
    _REEMB["t"] = time.monotonic()

    def rodar():
        try:
            conferir_reembolsos(tirar_passe)
        except Exception as e:
            banco.registrar_erro("compras_play.reembolsos", str(e))
    threading.Thread(target=rodar, daemon=True).start()


def minhas(email: str) -> list[dict]:
    return (banco.sis_estado_ler(email, CH) or {}).get("itens") or []
