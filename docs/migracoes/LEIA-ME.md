# Migração 006 · Clãs, Guerras e Reserva

Aditiva: cria tabelas `clan_*`, índices, gatilhos de imutabilidade dos livros e RLS. Não altera nenhuma tabela existente.

1. **Backup** (Supabase → Database → Backups) antes de aplicar em produção.
2. SQL Editor → cole e execute `clas_006_subir.sql` (idempotente; pode repetir).
3. Cole `clas_006_validar.sql`: `tabelas_criadas` = esperado; a consulta de RLS deve voltar **0 linhas**; gatilhos = esperado; 1 linha em `schema_versao`.
4. **Rollback** (`clas_006_reverter.sql`) apaga só `clan_*` e seus dados. Tem **trava**: se já existem lançamentos na Reserva, recusa. Só com backup feito e decisão consciente: rode antes, na mesma sessão, `set clan.forcar = 'sim';`.
5. A validação também confere: nenhuma política pública, nenhum privilégio para `anon`/`authenticated`, e os 4 livros imutáveis (UPDATE, DELETE e TRUNCATE barrados).

Regenerar após mudar o esquema: `python3 clan_schema.py` (um teste falha se os arquivos estiverem desatualizados).

## Migração 009 · Excluir conta

Cole `conta_009_subir.sql` no SQL Editor (pode repetir). Não apaga nem muda nenhum dado: só permite que as linhas de quem exclui a conta saiam do histórico do clã e do registro de líderes (editar continua proibido). O resultado deve ser **2**.
