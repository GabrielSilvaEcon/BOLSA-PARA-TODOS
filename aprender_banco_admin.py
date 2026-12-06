"""Aprender · PAINEL DO BANCO DE PERGUNTAS (só leitura, só para administradores).

Mostra, por área → trilha → lição → pergunta, de onde veio cada pergunta (fonte com link) e quando foi conferida, para a administração
saber o que está pronto, o que não tem fonte e o que está com a conferência vencida. Não altera nenhuma pergunta nem o progresso de ninguém.

Estado de cada pergunta:
  ok            tem fonte válida e foi conferida há menos de VALIDADE_DIAS
  vencida       foi conferida há mais de VALIDADE_DIAS
  sem_data      tem fonte mas não registra a data da conferência
  sem_fonte     não tem fonte
  fonte_quebrada cita uma fonte que não existe no catálogo ou sem link https
"""
from __future__ import annotations

import datetime as _dt

import aprender_areas as AA
import edu_conteudo as E
import jornada_conteudo as J

VALIDADE_DIAS = 180
ESTADOS = ("ok", "vencida", "sem_data", "sem_fonte", "fonte_quebrada")


def _chaves(fonte) -> list[str]:
    if not fonte:
        return []
    return [str(f) for f in fonte] if isinstance(fonte, (list, tuple)) else [str(fonte)]


def _fontes(chaves: list[str]) -> list[dict]:
    out = []
    for c in chaves:
        tit, url = E.FONTES.get(c, (c, ""))
        out.append({"chave": c, "titulo": tit, "url": url, "existe": c in E.FONTES})
    return out


def _estado(ex: dict, hoje: _dt.date) -> tuple[str, int | None]:
    chaves = _chaves(ex.get("fonte"))
    if not chaves:
        return "sem_fonte", None
    if any(c not in E.FONTES or not str(E.FONTES[c][1]).startswith("https://") for c in chaves):
        return "fonte_quebrada", None
    v = ex.get("validado")
    if not v:
        return "sem_data", None
    try:
        dias = (hoje - _dt.date.fromisoformat(str(v))).days
    except ValueError:
        return "sem_data", None
    return ("vencida" if dias > VALIDADE_DIAS else "ok"), dias


def _pergunta(ex: dict, hoje: _dt.date) -> dict:
    estado, dias = _estado(ex, hoje)
    import aprender_ajustes as AJ
    return {"id": ex.get("id"), "tipo": ex.get("tipo"), "pergunta": ex.get("pergunta") or "", "fontes": _fontes(_chaves(ex.get("fonte"))),
            "validado": ex.get("validado") or "", "dias": dias, "estado": estado, "editada": ex.get("id") in AJ.ids_editados()}


def _contagem(perguntas) -> dict:
    c = {e: 0 for e in ESTADOS}
    for p in perguntas:
        c[p["estado"]] += 1
    c["total"] = sum(c[e] for e in ESTADOS)
    return c


def _unidades_por_area() -> dict[str, list[dict]]:
    por: dict[str, list[dict]] = {a["id"]: [] for a in AA.AREAS}
    for u in J.UNIDADES:
        por.setdefault(AA.area_da_unidade(u["id"]), []).append(u)
    for aid, us in por.items():                       # mesma ordem que o jogador vê: as trilhas "Comece por aqui" primeiro
        ordem = AA.ORDEM_TRILHAS.get(aid, [])
        us.sort(key=lambda u: ordem.index(u["id"]) if u["id"] in ordem else len(ordem))
    return por


def _area_detalhe(area: dict, unidades: list[dict], hoje: _dt.date) -> dict:
    trilhas, todas = [], []
    for u in unidades:
        licoes = []
        for lid in u.get("licoes") or []:
            lic = J.LICAO_POR_ID.get(lid)
            if not lic:
                continue
            perguntas = [_pergunta(ex, hoje) for ex in lic["exercicios"]]
            todas += perguntas
            licoes.append({"id": lid, "titulo": lic.get("titulo") or lid, "contagem": _contagem(perguntas), "perguntas": perguntas})
        trilhas.append({"id": u["id"], "titulo": u.get("titulo") or u["id"], "contagem": _contagem([p for l in licoes for p in l["perguntas"]]), "licoes": licoes})
    return {"id": area["id"], "titulo": area.get("titulo") or area["id"], "icone": area.get("icone") or "", "contagem": _contagem(todas), "trilhas": trilhas}


def resumo(hoje: _dt.date | None = None) -> dict:
    """Visão geral: totais e uma linha por área (sem as perguntas)."""
    hoje = hoje or _dt.date.today()
    por = _unidades_por_area()
    areas = []
    for a in AA.AREAS:
        d = _area_detalhe(a, por.get(a["id"], []), hoje)
        areas.append({"id": d["id"], "titulo": d["titulo"], "icone": d["icone"], "contagem": d["contagem"], "trilhas": len(d["trilhas"])})
    geral = {e: sum(a["contagem"][e] for a in areas) for e in ESTADOS}
    geral["total"] = sum(a["contagem"]["total"] for a in areas)
    return {"validade_dias": VALIDADE_DIAS, "hoje": hoje.isoformat(), "geral": geral, "areas": areas}


def area(area_id: str, hoje: _dt.date | None = None) -> dict | None:
    """Uma área por inteiro: trilhas, lições e perguntas com fonte e estado. None se a área não existe."""
    hoje = hoje or _dt.date.today()
    a = next((x for x in AA.AREAS if x["id"] == area_id), None)
    if a is None:
        return None
    d = _area_detalhe(a, _unidades_por_area().get(area_id, []), hoje)
    d["validade_dias"] = VALIDADE_DIAS
    return d
