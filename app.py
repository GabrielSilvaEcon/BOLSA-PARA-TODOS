"""
TickerHunters · Painel de administração (Streamlit).

O jogo agora é o app (Flutter) + o servidor (api/main.py). Este site ficou só com o painel de administração: contas, auditoria,
erros, sistema, TickerCoins, consumo, custos, preços, assinaturas, uso e continuidade.

Rodar com: streamlit run app.py
"""
import base64

import streamlit as st

import admin_jogo_app
import conta_app
import marca
import usuarios


def _favicon():
    try:
        import io
        from PIL import Image
        return Image.open(io.BytesIO(base64.b64decode(marca.FAVICON.split(",", 1)[1])))
    except Exception:
        return "🧭"


st.set_page_config(page_title=f"{marca.NOME} · Administração", page_icon=_favicon(), layout="wide")
usuarios.exigir_login(marca.LOGO_GRANDE, marca.NOME)   # sem login não abre
usuarios.iniciar()

if not usuarios.pode("admin.resumo"):
    st.error("Este site agora é só o painel de administração. Para jogar, use o app TickerHunters.")
    if st.button("Sair"):
        usuarios.sair()
        st.rerun()
    st.stop()

with st.sidebar:
    st.markdown(f"**{marca.NOME}** · Administração")
    if st.button("Sair", use_container_width=True):
        usuarios.sair()
        st.rerun()

pg = st.navigation([
    st.Page(conta_app.pagina_admin, title="Administração", icon=":material/admin_panel_settings:", url_path="administracao", default=True),
    st.Page(admin_jogo_app.pagina, title="Jogo", icon=":material/sports_esports:", url_path="jogo"),
    st.Page(usuarios.pagina_conta, title="Minha conta", icon=":material/account_circle:", url_path="conta"),
])
pg.run()
