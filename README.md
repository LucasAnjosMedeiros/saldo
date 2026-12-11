
## O que faz
- Visão geral mensal (recebido/pago, pendências, previsão), lançamentos (pago/pendente, filtros/busca/edição/exclusão), planejamento por categoria, metas em BRL/USD, backup/restauração JSON, dados de exemplo, tema claro/escuro.

## Contas recorrentes
No SQL Editor do Supabase, execute `supabase_schema.sql` e, em seguida, `supabase/recurring.sql`. O segundo arquivo cria a tabela de contas recorrentes, as funções de geração mensal, o índice que evita débitos duplicados e o agendamento diário (quando o `pg_cron` está disponível).
