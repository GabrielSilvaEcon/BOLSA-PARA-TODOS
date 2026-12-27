"""google-services.json → os textos que o Firebase lê ao abrir o app (os mesmos nomes que o plugin google-services do Google gera).
São identificadores públicos do projeto, não senhas: vão dentro de qualquer app publicado."""
import json
import sys
from xml.sax.saxutils import escape

PACOTE = "com.tickerhunters.tickerhunters"
d = json.load(open(sys.argv[1], encoding="utf-8"))
if "private_key" in d:
    sys.exit("Este é o arquivo da CONTA DE SERVIÇO, que é segredo. Aqui vai o google-services.json.")
app = next((c for c in d["client"] if c["client_info"]["android_client_info"]["package_name"] == PACOTE), None)
if not app:
    sys.exit(f"O google-services.json não é do app {PACOTE}")
t = {"google_app_id": app["client_info"]["mobilesdk_app_id"], "gcm_defaultSenderId": d["project_info"]["project_number"],
     "google_api_key": app["api_key"][0]["current_key"], "project_id": d["project_info"]["project_id"]}
print('<?xml version="1.0" encoding="utf-8"?>\n<resources>\n' + "\n".join(f'  <string name="{k}" translatable="false">{escape(v)}</string>' for k, v in t.items()) + "\n</resources>")
