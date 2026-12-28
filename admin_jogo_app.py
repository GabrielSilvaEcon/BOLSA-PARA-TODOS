"""Tela do painel: administração do jogo (Jogador · Denúncias · Aviso geral). A lógica fica em admin_jogo.py."""
from __future__ import annotations

import streamlit as st

import admin_jogo as AJ
import banco
import usuarios

JOGOS = {"trade": "Trade Battle", "ticker": "Ticker Battle"}
from amigos import MOTIVOS


def _erro(e: Exception) -> None:
    st.error(str(e) or e.__class__.__name__)


def pagina() -> None:
    a = usuarios.ator()
    if not a or not usuarios.pode("admin.resumo"):
        st.error("Área exclusiva da administração.")
        return
    st.title("Jogo")
    aba_j, aba_d, aba_a, aba_c = st.tabs(["Jogador", "Denúncias", "Aviso geral", "Clãs de teste"])
    with aba_j:
        _jogador(a)
    with aba_d:
        _denuncias(a)
    with aba_a:
        _aviso(a)
    with aba_c:
        _clas_teste(a)


def _clas_teste(a) -> None:
    st.caption("Cria o clã fictício \"Ursos de Teste\" (5 membros) e põe 5 jogadores fictícios no clã do líder abaixo. Pode repetir: não duplica.")
    email = st.text_input("E-mail do líder do clã (a conta com que você joga)", value=getattr(a, "email", "") or "", key="aj_cla_teste")
    if st.button("Criar clãs de teste", type="primary", disabled=not email.strip()):
        import clan_teste
        try:
            r = clan_teste.semear(email.strip().lower())
            st.success(f"Pronto! Seu clã tem {r['membros_meu_cla']} membros e o clã \"{r['nome_rival']}\" tem {r['membros_rival']}.")
            if r.get("erro_fila"):
                st.error(f"O clã rival não entrou na fila de guerra: {r['erro_fila']}")
            elif r.get("rival_procurando"):
                st.info("O clã rival está procurando guerra 5×5 (ou já pareou com o seu). No app: Clã → Guerra → Procurar guerra → 5×5.")
        except Exception as e:
            _erro(e)


def _jogador(a) -> None:
    termo = st.text_input("Buscar por nome de usuário ou e-mail", value=st.session_state.pop("_aj_busca", ""), key="aj_busca")
    try:
        achados = AJ.buscar(a, termo)
    except Exception as e:
        return _erro(e)
    if termo and not achados:
        st.info("Nenhum jogador encontrado.")
    if not achados:
        return
    rot = {x["email"]: f"@{x['usuario'] or '—'} · {x['email']}" for x in achados}
    email = st.selectbox("Jogador", list(rot), format_func=rot.get)
    try:
        f = AJ.ficha(a, email)
    except Exception as e:
        return _erro(e)
    c = f["conta"]
    p = f.get("perfil") or {}
    st.subheader(f"@{p.get('usuario') or '—'}")
    st.caption(f"{email} · conta {c.get('status') or '?'} · papel {c.get('papel') or '?'} · desde {str(c.get('criado_em') or '')[:10]}")
    k = st.columns(4)
    k[0].metric("TickerCoins", f.get("moedas") if f.get("moedas") is not None else "—")
    est = f.get("partidas") or {}
    k[1].metric("Partidas", est.get("partidas", "—"))
    k[2].metric("Vitórias", est.get("vitorias", "—"))
    k[3].metric("Clã", (f.get("cla") or {}).get("nome") or "sem clã")
    tr = f.get("trofeus") or {}
    if tr:
        st.markdown("**Troféus da temporada**")
        st.table([{"Jogo": JOGOS.get(j, j), "Troféus": v["t"], "Recorde": v["max"], "Liga": v["divisao"]} for j, v in tr.items()])
    dens = f.get("denuncias") or []
    st.markdown(f"**Denúncias contra este jogador:** {len(dens)}")
    for d in dens[:10]:
        st.caption(f"{str(d.get('em'))[:16]} · {MOTIVOS.get(d.get('motivo'), d.get('motivo'))} · {d.get('texto') or ''}")

    st.divider()
    col1, col2 = st.columns(2)
    with col1:
        st.markdown("**Ajustar TickerCoins**")
        valor = st.number_input("Quantidade (negativo tira)", value=0, step=10, key="aj_val")
        just = st.text_input("Motivo", key="aj_just")
        if st.button("Aplicar ajuste", disabled=valor == 0):
            try:
                AJ.ajustar_moedas(a, email, int(valor), just)
                st.success("Ajuste feito.")
                st.rerun()
            except Exception as e:
                _erro(e)
    with col2:
        st.markdown("**Conta**")
        motivo = st.text_input("Motivo (o jogador vê)", key="aj_mot")
        if c.get("status") == "suspensa":
            if st.button("Reativar conta"):
                try:
                    AJ.definir_status(a, email, "ativa", motivo)
                    st.success("Conta reativada.")
                    st.rerun()
                except Exception as e:
                    _erro(e)
        elif st.button("Suspender conta (banir)", type="primary"):
            try:
                AJ.definir_status(a, email, "suspensa", motivo)
                st.success("Conta suspensa: o jogador sai do jogo e não entra mais.")
                st.rerun()
            except Exception as e:
                _erro(e)
        if st.button("Zerar o PIN do responsável", help="O responsável esqueceu o PIN. Apaga o PIN e desliga tudo o que ele liberou."):
            try:
                AJ.zerar_pin_responsavel(a, email, motivo)
                st.success("PIN apagado. O responsável já pode criar outro.")
            except Exception as e:
                _erro(e)


def _denuncias(a) -> None:
    try:
        lista = AJ.denuncias(a)
    except Exception as e:
        return _erro(e)
    if not lista:
        st.success("Nenhuma denúncia aberta.")
        return
    st.caption(f"{len(lista)} denúncia(s) aberta(s). A mais nova primeiro.")
    for d in lista:
        with st.container(border=True):
            st.markdown(f"**@{d.get('alvo_usuario') or '—'}** · {MOTIVOS.get(d.get('motivo'), d.get('motivo'))} · {str(d.get('em'))[:16]}")
            if d.get("texto"):
                st.write(d["texto"])
            if d.get("trecho"):
                st.caption(f"Mensagem denunciada: {d['trecho']}")
            b1, b2, b3 = st.columns(3)
            if d.get("email") and b1.button("Ver jogador", key=f"v{d['id']}"):
                st.session_state["_aj_busca"] = d["email"]
                st.info("Abra a aba Jogador: a busca já está preenchida.")
            if b2.button("Sem problema", key=f"o{d['id']}"):
                try:
                    AJ.resolver_denuncia(a, d["id"], "ok")
                    st.rerun()
                except Exception as e:
                    _erro(e)
            if d.get("email") and b3.button("Suspender e arquivar", key=f"s{d['id']}"):
                try:
                    AJ.definir_status(a, d["email"], "suspensa", MOTIVOS.get(d.get("motivo"), "Outro motivo"))
                    AJ.resolver_denuncia(a, d["id"], "punido")
                    st.rerun()
                except Exception as e:
                    _erro(e)


def _aviso(a) -> None:
    st.caption("O aviso chega para todas as contas ativas, em Mensagens > Sistema e no sino do app.")
    titulo = st.text_input("Título", max_chars=120, key="av_tit")
    texto = st.text_area("Mensagem", max_chars=1000, key="av_txt")
    conf = st.checkbox("Confirmo que quero mandar para TODOS os jogadores", key="av_conf")
    if st.button("Enviar aviso", type="primary", disabled=not (conf and titulo.strip())):
        try:
            r = AJ.enviar_aviso(a, titulo, texto)
            st.success(f"Aviso enviado para {r['enviados']} jogador(es).")
        except Exception as e:
            _erro(e)
    try:
        envs = AJ.avisos_enviados(a)
    except banco.ErroBanco:
        envs = []
    if envs:
        st.markdown("**Últimos avisos**")
        for v in envs:
            st.caption(f"{str(v.get('em'))[:16]} · {v.get('titulo')} · {v.get('enviados')} enviados")
