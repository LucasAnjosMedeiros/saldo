-- Saldo (Supabase) - esquema mínimo para 1 conta compartilhada
-- Execute no SQL Editor do Supabase.

create extension if not exists pgcrypto;

create table if not exists public.entries (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade default auth.uid(),
  title text not null,
  category text not null,
  amount_cents integer not null check (amount_cents > 0),
  date timestamptz not null,
  is_income smallint not null check (is_income in (0,1)),
  is_paid smallint not null default 1 check (is_paid in (0,1)),
  inserted_at timestamptz not null default now()
);

create table if not exists public.budgets (
  user_id uuid not null references auth.users(id) on delete cascade default auth.uid(),
  category text not null,
  limit_cents integer not null check (limit_cents >= 0),
  primary key (user_id, category)
);

create table if not exists public.goals (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade default auth.uid(),
  title text not null,
  target_cents integer not null check (target_cents > 0),
  saved_cents integer not null check (saved_cents >= 0),
  currency text not null check (currency in ('BRL','USD')),
  deadline timestamptz null,
  inserted_at timestamptz not null default now()
);

-- Permissões para usuários logados (sem isso o app recebe
-- "permission denied for table ..." e mostra erro de conexão)
grant usage on schema public to authenticated;
grant select, insert, update, delete on public.entries to authenticated;
grant select, insert, update, delete on public.budgets to authenticated;
grant select, insert, update, delete on public.goals to authenticated;

alter table public.entries enable row level security;
alter table public.budgets enable row level security;
alter table public.goals enable row level security;

create policy "entries own" on public.entries
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "budgets own" on public.budgets
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "goals own" on public.goals
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- Realtime (opcional, para atualizar nos 2 celulares automaticamente)
alter publication supabase_realtime add table public.entries;
alter publication supabase_realtime add table public.budgets;
alter publication supabase_realtime add table public.goals;

-- Contas recorrentes: execute também o arquivo supabase/recurring.sql.
-- Ele cria a tabela recurring_entries, as funções de geração mensal e o cron.

-- Metas com valor recorrente e histórico mensal: execute também o arquivo
-- supabase/goals_recurring.sql. Ele adiciona monthly_cents/starts_on na tabela
-- goals, cria a tabela goal_deposits e as funções de geração mensal.
