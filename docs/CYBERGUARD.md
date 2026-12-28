# CyberGuard: as portas do servidor

O Sentinela (`docs/SENTINELA.md`) cuida das contas; o CyberGuard cuida dos pedidos que chegam ao servidor. Regras fixas, sem IA e sem serviço novo.

| Proteção | Onde |
|---|---|
| Login: emissor, público, papel e validade conferidos aqui; assinatura e saída da conta conferidas pelo Supabase | `_token_plausivel`, `_usuario_supabase` em `api/main.py` |
| Login fora do ar vira "reconectando" (503), não tira ninguém do jogo | `_usuario_supabase` |
| Limites por minuto: por conta, por endereço sem conta e por endereço com acesso ainda não reconhecido | `_passou_do_geral` |
| Bloqueio temporário de endereço (15 min, até 1 h para reincidente), guardado no banco | `cyberguard.py` |
| Pedido de no máximo 256 KB | `CORPO_MAX` |
| Só a versão web do jogo pode chamar a API de um navegador | `ORIGENS` (`BPT_API_ORIGENS` troca) |
| Cabeçalhos de segurança em toda resposta | `cyberguard.Cabecalhos` |
| Falha técnica não mostra detalhe interno | `_erro` |
| Registros sem e-mail, senha, token nem endereço | `cyberguard._SemSegredos`, `_log` |
| Diário de incidentes (INFO, LOW, MEDIUM, HIGH, CRITICAL) | `cyberguard.EVENTOS`, mostrado na Central de segurança |
| Semgrep, pip-audit, Bandit, Gitleaks e o veredito "pode publicar" | `.github/workflows/seguranca.yml`, `.semgrep/tickerhunters.yml` |
| Conferência do Supabase, só leitura | `docs/migracoes/seg_010_conferir.sql` |

## Bloqueio de endereço
Acontece com 40 entradas falsas **diferentes** do mesmo endereço em 10 minutos. Um celular com o acesso vencido repete sempre a mesma e nunca conta. Quem já está
jogando na mesma rede não sente, e as páginas públicas continuam abertas. Quem ainda não entrou, nessa rede, espera. A administração desbloqueia na central.
O endereço é guardado só como código, com uma chave do servidor, e some 7 dias depois de vencer.

## Memória e reinício
Os contadores de 1 minuto ficam na memória: zerar um minuto não muda nada. Bloqueios, diário, casos e prêmios guardados ficam no banco. O diário soma por até
30 segundos antes de gravar; um reinício nesse intervalo perde essa soma. As travas "uma operação por vez" (`travas.py`) valem para **um** servidor: antes de
ligar uma segunda instância no Render, elas precisam ir para o banco.

## Voltar atrás
Nenhuma tabela mudou. No Render: serviço `tickerhunters-api` > aba dos deploys > versão anterior > Rollback. O que ficou em `config_sistema` com `cg|` e `cgb|`
é ignorado pela versão antiga. Só um item: para liberar de novo qualquer site, `BPT_API_ORIGENS=*` nas variáveis do Render.
