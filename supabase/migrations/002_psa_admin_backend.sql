-- PSA admin dashboard compatibility migration.
-- Existing PSA schema already defines profiles, orders and public.is_admin().
-- Do not recreate business tables or add a profiles.role column.

create table if not exists public.user_presence (
  user_id uuid primary key references auth.users(id) on delete cascade,
  last_seen_at timestamptz not null default now()
);

alter table public.user_presence enable row level security;

drop policy if exists "psa_presence_owner_select" on public.user_presence;
create policy "psa_presence_owner_select" on public.user_presence
  for select to authenticated using (user_id = auth.uid());

drop policy if exists "psa_presence_owner_insert" on public.user_presence;
create policy "psa_presence_owner_insert" on public.user_presence
  for insert to authenticated with check (user_id = auth.uid());

drop policy if exists "psa_presence_owner_update" on public.user_presence;
create policy "psa_presence_owner_update" on public.user_presence
  for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());

create or replace function public.psa_admin_dashboard_stats()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare result jsonb;
begin
  if not public.is_admin() then
    raise exception 'admin_only' using errcode = '42501';
  end if;

  select jsonb_build_object(
    'registered_users', (select count(*) from auth.users),
    'orders_total', (select count(*) from public.orders),
    'revenue_total', (
      select coalesce(sum(amount), 0)
      from public.orders
      where status in ('paid', 'delivered')
    ),
    'online_users', (
      select count(*) from public.user_presence
      where last_seen_at > now() - interval '5 minutes'
    )
  ) into result;
  return result;
end;
$$;

revoke all on function public.psa_admin_dashboard_stats() from public, anon;
grant execute on function public.psa_admin_dashboard_stats() to authenticated;

-- Authorization remains controlled by the existing public.is_admin() function.
