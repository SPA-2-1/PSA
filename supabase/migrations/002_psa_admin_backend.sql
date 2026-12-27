-- PSA Admin backend foundation
-- Run after 001_psa_wallet.sql. Never grant admin from browser/client code.

alter table public.profiles
  add column if not exists role text not null default 'customer'
  check (role in ('customer','admin')),
  add column if not exists display_name text,
  add column if not exists updated_at timestamptz not null default now();

create or replace function public.is_psa_admin()
returns boolean
language sql stable security definer
set search_path = public
as $$
  select exists (
    select 1 from public.profiles p
    where p.auth_user_id = auth.uid() and p.role = 'admin'
  );
$$;
revoke all on function public.is_psa_admin() from public;
grant execute on function public.is_psa_admin() to authenticated;

create table if not exists public.products (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  description text not null default '',
  category text not null default 'general',
  price bigint not null default 0 check (price >= 0),
  image_url text,
  stock integer not null default 0 check (stock >= 0),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete restrict,
  order_code text unique not null,
  status text not null default 'pending'
    check (status in ('pending','confirmed','processing','completed','cancelled','refunded')),
  subtotal bigint not null default 0 check (subtotal >= 0),
  total bigint not null default 0 check (total >= 0),
  note text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  product_id uuid references public.products(id) on delete set null,
  product_name text not null,
  quantity integer not null check (quantity > 0),
  unit_price bigint not null check (unit_price >= 0),
  line_total bigint not null check (line_total >= 0)
);

create table if not exists public.withdrawals (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete restrict,
  amount bigint not null check (amount >= 10000),
  bank_name text not null,
  account_number text not null,
  account_name text not null,
  status text not null default 'pending'
    check (status in ('pending','approved','rejected','paid')),
  admin_note text not null default '',
  created_at timestamptz not null default now(),
  reviewed_at timestamptz
);

create table if not exists public.psa_events (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  description text not null default '',
  discount_percent numeric(5,2) not null default 0 check (discount_percent between 0 and 100),
  starts_at timestamptz,
  ends_at timestamptz,
  is_active boolean not null default false,
  created_at timestamptz not null default now()
);

create table if not exists public.psa_notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users(id) on delete cascade,
  title text not null,
  body text not null,
  sent_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  read_at timestamptz
);

create table if not exists public.game_services (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  category text not null default 'game',
  description text not null default '',
  price bigint not null default 0 check (price >= 0),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.user_presence (
  user_id uuid primary key references auth.users(id) on delete cascade,
  last_seen_at timestamptz not null default now()
);

alter table public.products enable row level security;
alter table public.orders enable row level security;
alter table public.order_items enable row level security;
alter table public.withdrawals enable row level security;
alter table public.psa_events enable row level security;
alter table public.psa_notifications enable row level security;
alter table public.game_services enable row level security;
alter table public.user_presence enable row level security;
alter table public.profiles enable row level security;
alter table public.topups enable row level security;

-- Public catalog reads only active entries; writes are admin-only.
drop policy if exists "products_read_active" on public.products;
create policy "products_read_active" on public.products for select
  using (is_active or public.is_psa_admin());
drop policy if exists "products_admin_all" on public.products;
create policy "products_admin_all" on public.products for all
  to authenticated using (public.is_psa_admin()) with check (public.is_psa_admin());

-- Customers can only read their own orders/items. Admin can manage all.
drop policy if exists "orders_read_own_or_admin" on public.orders;
create policy "orders_read_own_or_admin" on public.orders for select to authenticated
  using (user_id = auth.uid() or public.is_psa_admin());
drop policy if exists "orders_customer_create" on public.orders;
create policy "orders_customer_create" on public.orders for insert to authenticated
  with check (user_id = auth.uid() and status = 'pending');
drop policy if exists "orders_admin_update" on public.orders;
create policy "orders_admin_update" on public.orders for update to authenticated
  using (public.is_psa_admin()) with check (public.is_psa_admin());

drop policy if exists "order_items_read_own_or_admin" on public.order_items;
create policy "order_items_read_own_or_admin" on public.order_items for select to authenticated
  using (exists(select 1 from public.orders o where o.id=order_id and (o.user_id=auth.uid() or public.is_psa_admin())));
drop policy if exists "order_items_customer_create_own" on public.order_items;
create policy "order_items_customer_create_own" on public.order_items for insert to authenticated
  with check (exists(select 1 from public.orders o where o.id=order_id and o.user_id=auth.uid() and o.status='pending'));
drop policy if exists "order_items_admin_all" on public.order_items;
create policy "order_items_admin_all" on public.order_items for all to authenticated
  using (public.is_psa_admin()) with check (public.is_psa_admin());

drop policy if exists "withdrawals_read_own_or_admin" on public.withdrawals;
create policy "withdrawals_read_own_or_admin" on public.withdrawals for select to authenticated
  using (user_id=auth.uid() or public.is_psa_admin());
drop policy if exists "withdrawals_create_own" on public.withdrawals;
create policy "withdrawals_create_own" on public.withdrawals for insert to authenticated
  with check (user_id=auth.uid() and status='pending');
drop policy if exists "withdrawals_admin_update" on public.withdrawals;
create policy "withdrawals_admin_update" on public.withdrawals for update to authenticated
  using (public.is_psa_admin()) with check (public.is_psa_admin());

drop policy if exists "events_read_active" on public.psa_events;
create policy "events_read_active" on public.psa_events for select
  using (is_active or public.is_psa_admin());
drop policy if exists "events_admin_all" on public.psa_events;
create policy "events_admin_all" on public.psa_events for all to authenticated
  using (public.is_psa_admin()) with check (public.is_psa_admin());

drop policy if exists "notifications_read_target" on public.psa_notifications;
create policy "notifications_read_target" on public.psa_notifications for select to authenticated
  using (user_id is null or user_id=auth.uid() or public.is_psa_admin());
drop policy if exists "notifications_admin_create" on public.psa_notifications;
create policy "notifications_admin_create" on public.psa_notifications for insert to authenticated
  with check (public.is_psa_admin() and sent_by=auth.uid());
drop policy if exists "notifications_owner_read_update" on public.psa_notifications;
create policy "notifications_owner_read_update" on public.psa_notifications for update to authenticated
  using (user_id=auth.uid()) with check (user_id=auth.uid());

drop policy if exists "games_read_active" on public.game_services;
create policy "games_read_active" on public.game_services for select
  using (is_active or public.is_psa_admin());
drop policy if exists "games_admin_all" on public.game_services;
create policy "games_admin_all" on public.game_services for all to authenticated
  using (public.is_psa_admin()) with check (public.is_psa_admin());

drop policy if exists "presence_owner_or_admin_read" on public.user_presence;
create policy "presence_owner_or_admin_read" on public.user_presence for select to authenticated
  using (user_id=auth.uid() or public.is_psa_admin());
drop policy if exists "presence_owner_upsert" on public.user_presence;
create policy "presence_owner_upsert" on public.user_presence for all to authenticated
  using (user_id=auth.uid()) with check (user_id=auth.uid());

-- Admin can inspect all profiles/top-ups; role changes remain admin-only.
drop policy if exists "profiles_admin_read" on public.profiles;
create policy "profiles_admin_read" on public.profiles for select to authenticated
  using (auth_user_id=auth.uid() or public.is_psa_admin());
drop policy if exists "profiles_admin_update" on public.profiles;
create policy "profiles_admin_update" on public.profiles for update to authenticated
  using (public.is_psa_admin()) with check (public.is_psa_admin());
drop policy if exists "topups_admin_read" on public.topups;
create policy "topups_admin_read" on public.topups for select to authenticated
  using (user_id=auth.uid() or public.is_psa_admin());

-- Only authenticated admins can read aggregate business metrics.
create or replace function public.psa_admin_dashboard_stats()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare result jsonb;
begin
  if not public.is_psa_admin() then
    raise exception 'admin_only' using errcode='42501';
  end if;
  select jsonb_build_object(
    'registered_users',(select count(*) from auth.users),
    'orders_total',(select count(*) from public.orders),
    'revenue_total',(select coalesce(sum(total),0) from public.orders where status in ('confirmed','processing','completed')),
    'online_users',(select count(*) from public.user_presence where last_seen_at > now()-interval '5 minutes')
  ) into result;
  return result;
end;
$$;
revoke all on function public.psa_admin_dashboard_stats() from public, anon;
grant execute on function public.psa_admin_dashboard_stats() to authenticated;

-- Mark a user as admin manually from SQL Editor after verifying their auth user ID.
-- Example:
-- update public.profiles set role='admin' where auth_user_id='AUTH-USER-UUID';
