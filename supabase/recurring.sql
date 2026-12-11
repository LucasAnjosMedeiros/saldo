-- Saldo: Contas recorrentes (Supabase)
-- Execute no SQL Editor do Supabase. Idempotente: pode rodar mais de uma vez.
--
-- Cada conta recorrente gera uma despesa paga por mês. A combinação
-- (user_id, source_recurring_id, source_period) é única, então uma mesma
-- conta nunca é debitada duas vezes no mesmo mês, mesmo com vários
-- dispositivos ou com o cron e o app gerando ao mesmo tempo.

create table if not exists public.recurring_entries (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade default auth.uid(),
  title text not null,
  category text not null,
  amount_cents integer not null check (amount_cents > 0),
  day_of_month smallint not null default 1 check (day_of_month between 1 and 31),
  active boolean not null default true,
  -- Primeiro dia permitido para gerar débitos. Contas novas começam no
  -- primeiro dia do mês atual, para que a despesa do mês já seja lançada.
  -- Ao reativar uma conta pausada, o app avança esta data para hoje,
  -- evitando cobrar os meses em que ela ficou pausada.
  starts_on date not null default date_trunc('month', current_date)::date,
  inserted_at timestamptz not null default now()
);

-- Bancos criados por uma versão anterior do recurso ainda não têm starts_on.
alter table public.recurring_entries
  add column if not exists starts_on date not null
  default date_trunc('month', current_date)::date;

alter table public.recurring_entries
  alter column starts_on set default date_trunc('month', current_date)::date;

update public.recurring_entries
set starts_on = date_trunc('month', current_date)::date
where starts_on is null;

alter table public.recurring_entries alter column starts_on set not null;

alter table public.entries
  add column if not exists source_recurring_id text,
  add column if not exists source_period text;

create unique index if not exists entries_recurring_period_uidx
  on public.entries (user_id, source_recurring_id, source_period)
  where source_recurring_id is not null and source_period is not null;

create index if not exists recurring_entries_user_active_idx
  on public.recurring_entries (user_id, active);

grant select, insert, update, delete on public.recurring_entries to authenticated;
alter table public.recurring_entries enable row level security;

drop policy if exists "recurring_entries own" on public.recurring_entries;
create policy "recurring_entries own" on public.recurring_entries
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

do $$
begin
  begin
    alter publication supabase_realtime add table public.recurring_entries;
  exception when duplicate_object then null;
  end;
end $$;

-- Gera as ocorrências vencidas de todos os usuários (usado pelo pg_cron).
create or replace function public.generate_recurring_entries(p_until date default current_date)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  r record;
  m date;
  last_month date;
  start_month date;
  due_day int;
  due_date date;
  period text;
  inserted_count integer := 0;
begin
  last_month := date_trunc('month', p_until)::date;

  for r in
    select id, user_id, title, category, amount_cents, day_of_month, starts_on
    from public.recurring_entries
    where active = true
  loop
    start_month := date_trunc('month', r.starts_on)::date;
    m := start_month;
    while m <= last_month loop
      period := to_char(m, 'YYYY-MM');
      due_day := least(
        r.day_of_month,
        extract(day from (m + interval '1 month - 1 day'))::int
      );
      due_date := m + (due_day - 1);
      -- Não cobra antes da criação/reativação nem meses futuros.
      if due_date >= r.starts_on and due_date <= p_until then
        insert into public.entries (
          id, user_id, title, category, amount_cents, date, is_income, is_paid,
          source_recurring_id, source_period
        ) values (
          'rec-' || r.id || '-' || period,
          r.user_id,
          r.title,
          r.category,
          r.amount_cents,
          due_date::timestamptz,
          0,
          1,
          r.id,
          period
        )
        on conflict (user_id, source_recurring_id, source_period)
          where source_recurring_id is not null and source_period is not null
          do nothing;
        if found then
          inserted_count := inserted_count + 1;
        end if;
      end if;
      m := (m + interval '1 month')::date;
    end loop;
  end loop;

  return inserted_count;
end;
$$;

revoke all on function public.generate_recurring_entries(date) from public;

-- Mesma rotina, restrita ao usuário autenticado. O app chama ao abrir.
create or replace function public.generate_my_recurring_entries(p_until date default current_date)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid;
  r record;
  m date;
  last_month date;
  start_month date;
  due_day int;
  due_date date;
  period text;
  inserted_count integer := 0;
begin
  uid := auth.uid();
  if uid is null then
    raise exception 'not authenticated';
  end if;
  last_month := date_trunc('month', p_until)::date;

  for r in
    select id, user_id, title, category, amount_cents, day_of_month, starts_on
    from public.recurring_entries
    where active = true and user_id = uid
  loop
    start_month := date_trunc('month', r.starts_on)::date;
    m := start_month;
    while m <= last_month loop
      period := to_char(m, 'YYYY-MM');
      due_day := least(
        r.day_of_month,
        extract(day from (m + interval '1 month - 1 day'))::int
      );
      due_date := m + (due_day - 1);
      if due_date >= r.starts_on and due_date <= p_until then
        insert into public.entries (
          id, user_id, title, category, amount_cents, date, is_income, is_paid,
          source_recurring_id, source_period
        ) values (
          'rec-' || r.id || '-' || period,
          r.user_id,
          r.title,
          r.category,
          r.amount_cents,
          due_date::timestamptz,
          0,
          1,
          r.id,
          period
        )
        on conflict (user_id, source_recurring_id, source_period)
          where source_recurring_id is not null and source_period is not null
          do nothing;
        if found then
          inserted_count := inserted_count + 1;
        end if;
      end if;
      m := (m + interval '1 month')::date;
    end loop;
  end loop;

  return inserted_count;
end;
$$;

revoke all on function public.generate_my_recurring_entries(date) from public;
grant execute on function public.generate_my_recurring_entries(date) to authenticated;

-- Se a extensão pg_cron estiver habilitada, gera todos os dias às 3h05 (UTC).
-- Sem pg_cron, o app gera ao abrir e o fallback local cobre o mesmo mês.
do $$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    begin
      perform cron.unschedule('saldo-generate-recurring');
    exception when others then null;
    end;
    perform cron.schedule(
      'saldo-generate-recurring',
      '5 3 * * *',
      $job$select public.generate_recurring_entries(current_date);$job$
    );
  end if;
exception when undefined_table or invalid_schema_name then
  null;
end $$;
