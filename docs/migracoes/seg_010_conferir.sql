-- SÓ LEITURA: não muda nada. Supabase > SQL Editor > colar e rodar. Cada bloco deve voltar SEM LINHAS; o que aparecer é uma porta para fechar.
-- O app nunca fala com as tabelas: só o servidor, com a chave secreta. Por isso o certo é RLS ligada e NENHUMA política para o público.

-- 1. Tabelas sem Row Level Security
select 'sem RLS' as problema, tablename as onde from pg_tables where schemaname = 'public' and not rowsecurity
union all
-- 2. Políticas que abrem uma tabela ao público ou a quem tem login
select 'politica aberta', tablename || ' / ' || policyname || ' (' || cmd || ')' from pg_policies
 where schemaname = 'public' and roles && array['public', 'anon', 'authenticated']::name[]
union all
-- 3. Funções que o público pode chamar pela internet (RPC). Funções de gatilho não são chamáveis e ficam de fora
select 'funcao publica', p.proname || case when p.prosecdef then ' (com poderes do dono!)' else '' end
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname = 'public' and p.prorettype <> 'trigger'::regtype
   and (has_function_privilege('anon', p.oid, 'execute') or has_function_privilege('authenticated', p.oid, 'execute'))
   and not exists (select 1 from pg_depend d where d.objid = p.oid and d.deptype = 'e')
union all
-- 4. Visões que furam a RLS das tabelas de baixo
select 'visao sem security_invoker', c.relname from pg_class c join pg_namespace n on n.oid = c.relnamespace
 where n.nspname = 'public' and c.relkind = 'v' and not coalesce(c.reloptions::text ilike '%security_invoker=true%', false)
union all
-- 5. Baldes de arquivos públicos
select 'balde publico', id from storage.buckets where public;

-- Para fechar uma tabela que apareceu no bloco 1 (troque NOME): alter table public.NOME enable row level security;
-- Para voltar atrás:                                             alter table public.NOME disable row level security;
