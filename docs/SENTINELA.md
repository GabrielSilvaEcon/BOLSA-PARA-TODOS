# Sentinela: a segurança do jogo

Regras fixas no servidor, sem IA e sem serviço novo. Ele percebe, guarda a prova, avisa e age aos poucos. **Nunca suspende uma conta sozinho.**

| Parte | Onde |
|---|---|
| Uma operação por vez em cada conta | `travas.py`, `_Rota` e `_uma_por_vez` em `api/main.py` |
| Limite geral de pedidos e endereço verdadeiro | `_passou_do_geral`, `_ip` em `api/main.py` |
| Detecção, casos, ações e central | `sentinela.py` |
| Tela da administração | `app/lib/central_seguranca.dart` (Configurações > Administração) |
| Cópia diária cifrada e provada | `copia_banco.py`, `.github/workflows/copia_banco.yml` |
| Erros das telas do app | `app/lib/erros_app.dart` → `POST /erros/app` → tabela `erros` |

## Sinais
Os pesos estão em `SINAIS` e os limites em `LIMITES`. Risco alto exige 60 pontos **e** dois sinais diferentes nos últimos 7 dias. Falha do servidor ou da internet
nunca vira sinal: aparece só como "falha técnica".

## Degraus
1. Registra a ocorrência, com os números medidos.
2. Avisa a administração.
3. Pede uma confirmação simples antes da próxima busca (só no modo proteger, risco alto).
4. Guarda o prêmio da vitória (só no modo proteger, risco alto, ou se a administração mandar). Derrotas valem sempre.
5. Desconecta os aparelhos (só a administração).
6. "Foi engano" paga tudo o que ficou guardado, uma vez só; "É fraude" mantém guardado e pode ser desfeito.

O jogo começa em **observar**. Quem muda é a administração, na central. "Foi engano" repetido no mesmo sinal reduz o peso dele; a calibração diária só afrouxa os limites.

## Dados
`sen|<conta>|<dia>|<sinal>` e `senj|<conta>` em `config_sistema` (90 dias; somem ao excluir a conta), ritmo em `monitor_estado`, ações em `auditoria`. Sem e-mail nem senha.

## Cópia e recuperação
Todo dia: lê as tabelas, cifra, guarda no balde privado `copias` do Supabase, baixa de volta, monta um banco vazio e compara linha por linha. Ficam 30 dias.
- Consultar: `python copia_banco.py abrir 2026-12-28 saida.db`
- Devolver o que sumiu: `python copia_banco.py recolocar 2026-12-28 monitor_estado,tickercoins` (não muda o que existe; quem excluiu a conta não volta)

Limites: a cópia mora no mesmo Supabase, então não protege contra a perda do projeto inteiro. As senhas do login não entram na cópia.

## O que ele não pega
Um robô que imite bem o ritmo de uma pessoa, contas ligadas que não joguem entre si e troca de aparelho: não identificamos aparelhos, para proteger os menores de idade.
