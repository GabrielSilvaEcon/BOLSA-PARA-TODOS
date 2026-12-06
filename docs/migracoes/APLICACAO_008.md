# Migração 008 · Ajustes do banco de perguntas do Aprender

Aditiva: cria só `apr_ajustes` e `apr_fontes` (RLS ligado, sem acesso público). Não altera nenhuma tabela existente.

1. **Backup** (Supabase → Database → Backups) antes de aplicar.
2. SQL Editor → cole e execute `aj_008_subir.sql` (idempotente; pode repetir).
3. Cole `aj_008_validar.sql`: a linha deve sair **2 | 0 | 0 | 0 | 1** (tabelas, sem RLS, políticas, grants públicos, versão 8).
4. **Rollback** (`aj_008_reverter.sql`) apaga só as duas tabelas (as edições feitas no painel). O conteúdo original do Aprender continua no código.

Sem a migração nada quebra: o Aprender usa o conteúdo original e o painel avisa que não conseguiu gravar.
Regenerar após mudar o esquema: `python3 aprender_ajustes_schema.py` (um teste falha se os arquivos estiverem desatualizados).
