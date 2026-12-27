"""Cópia dos dados: traz tudo o que é da pessoa, e das outras só o nome de usuário."""
import json

import banco
import exportacao as EX
import moderacao as MO
import protecao as PT
import tickercoins as TC
import empurrar
from test_clan_servico import db  # noqa: F401
from test_exclusao_conta import _vida_no_cla

A, B, C = "u00@x.com", "u01@x.com", "u02@x.com"


def test_copia_completa_e_sem_dados_dos_outros(db):
    for e, u in ((A, "ana"), (B, "beto"), (C, "caio")):
        if not banco.sis_conta_por_id(e):
            banco.sis_criar_conta({"id": e, "email": e, "nome": u, "papel": "usuario", "status": "ativa", "email_verificado": 1, "criado_em": "2026-01-01"})
        banco.sis_estado_gravar(e, "perfil_jogador", {"usuario": u})
    _vida_no_cla(A, B, C)
    ator = banco.Ator(id=A, email=A)
    banco.bloquear(ator, banco._h_conta(C))
    TC.creditar(A, 30, "video", "Vídeo", "v1")
    MO.registrar(A, "advertencia", "ofensa")
    banco.sis_estado_gravar(A, PT.CH, {"pin": "CODIGO-DO-PIN", "limite_min": 60})
    banco.sis_estado_gravar(A, empurrar.CH, {"ap": [{"t": "ENDERECO-DO-CELULAR"}]})
    d = EX.montar(ator)
    assert "nao_consegui_ler_agora" not in d
    for k in ("cla_mensagens", "mensagens_com_amigos", "tickercoins_extrato", "punicoes", "cla_participacao", "cla_avisos_publicados", "cla_convites", "jogo", "conta"):
        assert d[k], k
    t = json.dumps(d, ensure_ascii=False, default=str)
    for nao in (B, C, banco._h_conta(B), banco._h_conta(C), "CODIGO-DO-PIN", "ENDERECO-DO-CELULAR", "senha_hash"):
        assert nao not in t, nao
    assert A in t and "@beto" in t and d["mensagens_com_amigos"][0] == {"de": "você", "para": "@beto", "texto": "mensagem de amigo", "em": d["mensagens_com_amigos"][0]["em"], "lida_em": None}
    assert d["jogo"]["protecao"]["dados"] == {"limite_min": 60, "pin_criado": True} and d["amizades"]["bloqueados"] == ["@caio"]
