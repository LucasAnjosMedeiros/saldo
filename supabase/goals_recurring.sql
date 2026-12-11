-- Saldo: Metas com valor recorrente e histórico mensal (Supabase)
-- Execute no SQL Editor do Supabase. Idempotente: pode rodar mais de uma vez.
--
-- Cada meta pode ter um valor mensal (monthly_cents). Todo mês esse valor é
-- somado ao "guardado" (saved_cents) da meta, SEM criar lançamentos no saldo.
-- Os depósitos (manuais e recorrentes) ficam registrados em goal_deposits,
-- permitindo ver quanto foi guardado por mês em cada meta.

-- 1) Novas colunas na tabela goals
alter table public.goals
  add column if not exists monthly_cents integer not null default 0
    check (monthly_cents >= 0);

alter table public.goals
  add column if not exists starts_on date not null
    default date_trunc('month', current_date)::date;

-- 2) Histórico de depósitos (um registro por "guardar"/"retirar"/recorrente)
create table if not exists public.goal_deposits (
  id text primary key,
  goal_id text not null references public.goals(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade default auth.uid(),
  amount_cents integer not null check (amount_cents <> 0),
  date timestamptz not null,
  source text not null default 'manual' check (source in ('manual','recurring')),
  source_period text,
  inserted_at timestamptz not null default now()
);

-- Uma meta nunca recebe duas contribuições recorrentes no mesmo mês.
create unique index if not exists goal_deposits_recurring_period_uidx
  on public.goal_deposits (goal_id, source_period)
  where source_period is not null;

create index if not exists goal_deposits_goal_date_idx
  on public.goal_deposits (goal_id, date desc);

grant select, insert, update, delete on public.goal_deposits to authenticated;
alter table public.goal_deposits enable row level security;

drop policy if exists "goal_deposits own" on public.goal_deposits;
create policy "goal_deposits own" on public.goal_deposits
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

do $$
begin
  begin
    alter publication supabase_realtime add table public.goal_deposits;
  exception when duplicate_object then null;
  end;
end $$;

-- 3) Aplica as contribuições mensais de todos os usuários (usado pelo pg_cron).
create or replace function public.generate_goal_contributions(p_until date default current_date)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  g record;
  m date;
  last_month date;
  start_month date;
  period text;
  current_saved integer;
  contribution integer;
  inserted_count integer := 0;
begin
  last_month := date_trunc('month', p_until)::date;

  for g in
    select id, user_id, target_cents, saved_cents, monthly_cents, starts_on
    from public.goals
    where monthly_cents > 0
  loop
    start_month := date_trunc('month', g.starts_on)::date;
    current_saved := g.saved_cents;
    m := start_month;
    while m <= last_month loop
      period := to_char(m, 'YYYY-MM');
      if current_saved < g.target_cents then
        contribution := least(g.monthly_cents, g.target_cents - current_saved);
        insert into public.goal_deposits (
          id, goal_id, user_id, amount_cents, date, source, source_period
        ) values (
          'rec-' || g.id || '-' || period,
          g.id, g.user_id, contribution, m::timestamptz, 'recurring', period
        )
        on conflict (goal_id, source_period)
          where source_period is not null
          do nothing;
        if found then
          current_saved := current_saved + contribution;
          update public.goals set saved_cents = current_saved where id = g.id;
          inserted_count := inserted_count + 1;
        end if;
      end if;
      m := (m + interval '1 month')::date;
    end loop;
  end loop;

  return inserted_count;
end;
$$;

revoke all on function public.generate_goal_contributions(date) from public;

-- 4) Mesma rotina, restrita ao usuário autenticado. O app chama ao abrir.
create or replace function public.generate_my_goal_contributions(p_until date default current_date)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid;
  g record;
  m date;
  last_month date;
  start_month date;
  period text;
  current_saved integer;
  contribution integer;
  inserted_count integer := 0;
begin
  uid := auth.uid();
  if uid is null then
    raise exception 'not authenticated';
  end if;
  last_month := date_trunc('month', p_until)::date;

  for g in
    select id, user_id, target_cents, saved_cents, monthly_cents, starts_on
    from public.goals
    where monthly_cents > 0 and user_id = uid
  loop
    start_month := date_trunc('month', g.starts_on)::date;
    current_saved := g.saved_cents;
    m := start_month;
    while m <= last_month loop
      period := to_char(m, 'YYYY-MM');
      if current_saved < g.target_cents then
        contribution := least(g.monthly_cents, g.target_cents - current_saved);
        insert into public.goal_deposits (
          id, goal_id, user_id, amount_cents, date, source, source_period
        ) values (
          'rec-' || g.id || '-' || period,
          g.id, g.user_id, contribution, m::timestamptz, 'recurring', period
        )
        on conflict (goal_id, source_period)
          where source_period is not null
          do nothing;
        if found then
          current_saved := current_saved + contribution;
          update public.goals set saved_cents = current_saved where id = g.id;
          inserted_count := inserted_count + 1;
        end if;
      end if;
      m := (m + interval '1 month')::date;
    end loop;
  end loop;

  return inserted_count;
end;
$$;

revoke all on function public.generate_my_goal_contributions(date) from public;
grant execute on function public.generate_my_goal_contributions(date) to authenticated;

-- 5) Se o pg_cron estiver habilitado, aplica todos os dias às 3h10 (UTC).
-- Sem pg_cron, o app aplica ao abrir e o fallback local cobre o mesmo mês.
do $$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    begin
      perform cron.unschedule('saldo-generate-goal-contributions');
    exception when others then null;
    end;
    perform cron.schedule(
      'saldo-generate-goal-contributions',
      '10 3 * * *',
      $job$select public.generate_goal_contributions(current_date);$job$
    );
  end if;
exception when undefined_table or invalid_schema_name then
  null;
end $$;
