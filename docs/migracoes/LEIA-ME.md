# Migração 006 · Clãs, Guerras e Reserva

Aditiva: cria tabelas `clan_*`, índices, gatilhos de imutabilidade dos livros e RLS. Não altera nenhuma tabela existente.

1. **Backup** (Supabase → Database → Backups) antes de aplicar em produção.
2. SQL Editor → cole e execute `clas_006_subir.sql` (idempotente; pode repetir).
3. Cole `clas_006_validar.sql`: `tabelas_criadas` = esperado; a consulta de RLS deve voltar **0 linhas**; gatilhos = esperado; 1 linha em `schema_versao`.
4. **Rollback** (`clas_006_reverter.sql`) apaga só `clan_*` e seus dados; use apenas antes de haver saldos reais.

Regenerar após mudar o esquema: `python3 clan_schema.py` (um teste falha se os arquivos estiverem desatualizados).
