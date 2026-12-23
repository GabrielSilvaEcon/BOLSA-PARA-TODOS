"""Desafio X1 no bate-papo do clã, no molde da troca de setups: um membro propõe, o desafio aparece no meio da conversa e o primeiro que aceitar joga.

Guardado na configuração (sem tabela nova):
 · `cdf|<clã>|<conta>`  o desafio aberto (um por membro): {id, de, corrida, em, aceito?}
 · `cdv|<clã>|<conta>`  a última vez que o app de quem desafiou deu sinal. Fica em outra linha para o sinal nunca apagar um aceite.
 · `cdx|<id>`           a vaga: só uma pessoa por vez tenta aceitar.
A partida só nasce no aceite. Quem desafiou precisa estar com o app aberto: sem sinal, o desafio some da conversa."""
import time
from datetime import datetime, timezone

import banco
import trader_battle as TB
import trader_online_dados as OL

VALIDADE_S = 180.0
SINAL_S = 15.0            # sem sinal por mais que isto, quem desafiou saiu do app
SINAL_GRAVA_S = 5.0
ACEITO_S = 60.0           # quanto tempo o aviso "a partida começou" fica guardado para quem desafiou
VAGA_S = 30.0             # vaga presa por uma queda no meio do aceite
CORRIDAS = ("rapida", "vivo")


class ErroDesafio(Exception):
    pass


def _chave(clan_id: str, email: str) -> str:
    return f"cdf|{clan_id}|{banco._h_conta(email)}"


def _sinal(clan_id: str, email: str) -> str:
    return f"cdv|{clan_id}|{banco._h_conta(email)}"


def _membro(clan_id: str, email: str) -> None:
    import clan_servico as CS
    if not CS.membro(clan_id, email):
        raise ErroDesafio("Só membros do clã podem fazer isso.")


def _hora(t: float) -> str:
    return datetime.fromtimestamp(t, timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.000Z")


def _aberto(d: dict, agora: float) -> bool:
    return bool(d.get("id")) and not d.get("aceito") and agora - float(d.get("em") or 0) <= VALIDADE_S


def _apagar(clan_id: str, email: str) -> None:
    banco.cfg_apagar(_chave(clan_id, email))
    banco.cfg_apagar(_sinal(clan_id, email))


def _visto(clan_id: str, email: str) -> float:
    return float(banco.cfg_ler(_sinal(clan_id, email)).get("em") or 0)


def listar(clan_id: str, email: str) -> dict:
    """Os desafios abertos do clã. Para quem desafiou, serve também de sinal de vida e traz `comecou` quando alguém aceitou."""
    _membro(clan_id, email)
    agora, minha, comecou, out = time.time(), _chave(clan_id, email), None, []
    for r in banco._cfg_prefixo(f"cdf|{clan_id}|", 100):
        d = r["dados"]
        if r["id"] == minha:
            if d.get("aceito"):
                if agora - float(d.get("aceito_em") or 0) <= ACEITO_S and OL.partida_ativa(email) == d["aceito"]:
                    comecou = d["aceito"]
                else:
                    _apagar(clan_id, email)
                continue
            if not _aberto(d, agora):
                _apagar(clan_id, email)
                continue
            if agora - _visto(clan_id, email) > SINAL_GRAVA_S:
                banco.cfg_gravar(_sinal(clan_id, email), {"em": agora})
        else:
            import clan_servico as CS
            if (not _aberto(d, agora) or agora - _visto(clan_id, d["de"]) > SINAL_S or not CS.membro(clan_id, d["de"])
                    or banco._bloqueio_entre(banco._h_conta(email), banco._h_conta(d["de"]))):
                continue
        out.append({"id": d["id"], "de": d["de"], "meu": r["id"] == minha, "corrida": d["corrida"], "desde": _hora(d["em"]),
                    "resta": max(0, int(VALIDADE_S - (agora - d["em"])))})
    return {"desafios": sorted(out, key=lambda x: x["desde"]), "comecou": comecou, "validade": int(VALIDADE_S)}


def propor(clan_id: str, email: str, corrida: str) -> dict:
    import uuid
    _membro(clan_id, email)
    if corrida not in CORRIDAS:
        raise ErroDesafio("Modo de batalha inválido.")
    agora = time.time()
    if _aberto(banco.cfg_ler(_chave(clan_id, email)), agora):
        raise ErroDesafio("Você já tem um desafio aberto no bate-papo.")
    if OL.partida_ativa(email):
        raise ErroDesafio("Você já está em uma partida em andamento. Termine ou saia dela para desafiar.")
    banco.cfg_gravar(_sinal(clan_id, email), {"em": agora})
    banco.cfg_gravar(_chave(clan_id, email), {"id": uuid.uuid4().hex, "de": email, "corrida": corrida, "em": agora})
    return listar(clan_id, email)


def cancelar(clan_id: str, email: str) -> dict:
    if not banco.cfg_ler(_chave(clan_id, email)).get("aceito"):          # já aceito: a partida existe e quem desafiou precisa saber
        _apagar(clan_id, email)
    return listar(clan_id, email)


def _pegar_vaga(did: str, agora: float) -> bool:
    chave = f"cdx|{did}"
    for _ in range(2):
        try:
            banco._cfg_inserir(chave, {"em": agora})
            return True
        except banco.Duplicado:
            if agora - float(banco.cfg_ler(chave).get("em") or agora) <= VAGA_S:
                return False
            banco.cfg_apagar(chave)
    return False


def aceitar(clan_id: str, email: str, de: str, did: str, agora_jogo: float) -> dict:
    """Cria a partida em nome de quem desafiou, entra e começa na hora para os dois. Dois toques ao mesmo tempo: só o primeiro joga."""
    if de == email:
        raise ErroDesafio("Este desafio é seu.")
    _membro(clan_id, email)
    _membro(clan_id, de)
    if banco._bloqueio_entre(banco._h_conta(email), banco._h_conta(de)):
        raise ErroDesafio("Este desafio não está mais disponível.")
    agora = time.time()
    if not _pegar_vaga(did, agora):
        raise ErroDesafio("Outra pessoa aceitou primeiro.")
    try:
        d = banco.cfg_ler(_chave(clan_id, de))                            # lido já com a vaga na mão
        if d.get("id") == did and d.get("aceito"):
            raise ErroDesafio("Outra pessoa aceitou primeiro.")
        if d.get("id") != did or not _aberto(d, agora) or agora - _visto(clan_id, de) > SINAL_S:
            raise ErroDesafio("Este desafio não está mais disponível.")
        if OL.partida_ativa(email):
            raise ErroDesafio("Você já está em uma partida em andamento. Termine ou saia dela para aceitar.")
        if OL.partida_ativa(de):
            _apagar(clan_id, de)
            raise ErroDesafio("Quem desafiou já entrou em outra partida.")
        s = OL.criar_sala(de, TB.spec_corrida(d["corrida"])["tf"], agora_jogo, TB.FORMATO_PADRAO, d["corrida"])
        if not s.get("codigo"):
            raise ErroDesafio("Quem desafiou já entrou em outra partida.")
        try:
            OL.entrar_na_sala(email, s["codigo"], agora_jogo)
            OL.iniciar(s["id"], de, agora_jogo)
        except Exception:
            for e in (email, de):                                         # não deu para começar: ninguém fica preso numa partida vazia
                try:
                    OL.sair(s["id"], e, agora_jogo)
                except Exception:
                    pass
            raise
        banco.cfg_gravar(_chave(clan_id, de), {**d, "aceito": s["id"], "aceito_em": agora})
        return {"id": s["id"]}
    finally:
        banco.cfg_apagar(f"cdx|{did}")
