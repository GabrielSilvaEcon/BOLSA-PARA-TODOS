"""Caderno de trilhas do Aprender: monta trilhas inteiras (cartão, aula curta, 8 perguntas por lição e o Desafio de 10) a partir de textos.

Nos arquivos que usam o caderno, a resposta certa de `E` e `C` é sempre a PRIMEIRA opção escrita; quem espalha pelas quatro posições é o caderno,
do mesmo jeito para todo mundo. Só monta dicionários (sem banco e sem tela)."""
from __future__ import annotations

import aprender_formatos as F


def E(p, op, x): return F.E(p, op, 0, x)
def C(p, op, x): return F.C(p, op, 0, x)


class Caderno:
    def __init__(self, validado: str):
        self.validado, self.vez = validado, 0
        self.unidades: list[dict] = []
        self.aulas: list[dict] = []
        self.licoes: list[dict] = []
        self.niveis: dict[str, str] = {}

    def trilha(self, uid, area, titulo, icone, svg, cor, descricao):
        self.unidades.append(dict(id=uid, area=area, titulo=titulo, icone=icone, icone_svg=svg, cor=cor, descricao=descricao, licoes=[]))

    def _pergunta(self, e: dict, fontes: list[str]) -> dict:
        e = dict(e, fonte=list(fontes), validado=self.validado)
        if e["tipo"] in ("escolha", "completar") and not e.get("tocar"):
            ops, alvo = list(e["opcoes"]), (self.vez * 3 + self.vez // 4) % 4
            ops[0], ops[alvo] = ops[alvo], ops[0]
            e.update(opcoes=ops, correta=alvo)
            self.vez += 1
        return e

    def _por(self, lid, nivel, exercicios, **campos):
        self.licoes.append(dict(id=lid, unidade=self.unidades[-1]["id"], exercicios=exercicios, **campos))
        self.unidades[-1]["licoes"].append(lid)
        self.niveis[lid] = nivel

    def licao(self, lid, titulo, icone, svg, nivel, fontes, cartao, texto, *exercicios):
        """Uma lição na última trilha aberta."""
        fs, aula = fontes.split(), "a" + lid[1:]
        self.aulas.append(dict(id=aula, titulo=titulo, min=3, assunto="fundamentos", dificuldade=nivel, relacionadas=[], fontes=fs, iniciante=texto))
        self._por(lid, nivel, [self._pergunta(e, fs) for e in exercicios], titulo=titulo, icone=icone, icone_svg=svg, aula=aula, cartao=cartao)

    def desafio(self, *perguntas):
        """O fim da trilha: 10 perguntas misturadas, cada uma com as fontes da lição de onde ela sai."""
        fontes, u = {a["id"]: a["fontes"] for a in self.aulas}, self.unidades[-1]
        self._por("l_desafio_" + u["id"], "avancado", [self._pergunta(e, fontes["a" + lid[1:]]) for lid, e in perguntas], titulo="Desafio: " + u["titulo"],
                  icone="🏆", icone_svg="estrela", aula=None, desafio=True,
                  cartao="Hora de misturar tudo o que você viu nesta trilha. São 10 perguntas, com casos e manchetes inventados.")
