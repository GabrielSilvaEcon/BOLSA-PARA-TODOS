# E-mails do login (Supabase)

Cada e-mail é um modelo só: ele sai no idioma que o jogador usa no jogo (sem idioma gravado, português do Brasil).

## 1. Colar os modelos
Supabase → **Authentication** → **Emails** → **Templates**:

| Modelo no Supabase | Assunto (Subject) | Corpo (Body) |
|---|---|---|
| Confirm signup | `confirmar-conta.assunto.txt` | `confirmar-conta.html` |
| Reset password | `trocar-senha.assunto.txt` | `trocar-senha.html` |

Cole o conteúdo inteiro dos arquivos e salve. Se algo for colado pela metade, o Supabase manda o e-mail padrão dele, em inglês.

## 2. Endereço do app
Authentication → **URL Configuration** → **Redirect URLs** precisa ter `io.supabase.tickerhunters://login-callback/` (é o mesmo do login com o Google).

## 3. Antes de lançar: serviço de envio próprio (SMTP)
O envio que vem no Supabase é só para testes: poucos e-mails por hora (2, segundo a documentação) e pode não entregar para quem não é da equipe do projeto.
Para jogadores de verdade, configure em Authentication → **Emails** → **SMTP Settings**. A senha do serviço de envio vai só ali, nunca no código nem em conversa.

## Mudar um texto
Edite `tools/emails/textos.json` e rode `python3 tools/emails/montar.py`. Depois cole de novo no Supabase.
