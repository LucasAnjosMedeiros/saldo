-- Saldo (Supabase) - correção de permissões (GRANT) e RLS
-- Erro: "permission denied for table entries/budgets/goals"
-- Execute este arquivo no SQL Editor do Supabase.
-- Pode rodar mais de uma vez (é idempotente).

-- 1) Acesso ao schema
grant usage on schema public to anon, authenticated;

-- 2) Privilégios nas tabelas para usuários logados (o app exige login)
grant select, insert, update, delete on public.entries to authenticated;
grant select, insert, update, delete on public.budgets to authenticated;
grant select, insert, update, delete on public.goals to authenticated;

-- 3) Garante RLS ligado (segurança por usuário)
alter table public.entries enable row level security;
alter table public.budgets enable row level security;
alter table public.goals enable row level security;

-- 4) (Re)cria as políticas de "cada um vê só o que é seu"
drop policy if exists "entries own" on public.entries;
create policy "entries own" on public.entries
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

drop policy if exists "budgets own" on public.budgets;
create policy "budgets own" on public.budgets
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

drop policy if exists "goals own" on public.goals;
create policy "goals own" on public.goals
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- 5) Realtime (ignora erro se a tabela já estiver na publicação)
do $$
begin
  begin
    alter publication supabase_realtime add table public.entries;
  exception when duplicate_object then null;
  end;
  begin
    alter publication supabase_realtime add table public.budgets;
  exception when duplicate_object then null;
  end;
  begin
    alter publication supabase_realtime add table public.goals;
  exception when duplicate_object then null;
  end;
end $$;
