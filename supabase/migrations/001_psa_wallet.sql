-- PSA: tài khoản, ví và nạp tiền tự động
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text unique not null,
  balance bigint not null default 0 check (balance >= 0),
  created_at timestamptz not null default now()
);

create table if not exists public.topups (
  id bigserial primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  amount bigint not null check (amount >= 10000),
  code text unique not null,
  status text not null default 'pending' check (status in ('pending','paid')),
  created_at timestamptz not null default now(),
  paid_at timestamptz
);

alter table public.profiles enable row level security;
alter table public.topups enable row level security;

create policy "xem hồ sơ của mình" on public.profiles for select using (auth.uid() = id);
create policy "xem nạp của mình" on public.topups for select using (auth.uid() = user_id);
create policy "tạo lệnh nạp của mình" on public.topups for insert
  with check (auth.uid() = user_id and status = 'pending');

-- tự tạo hồ sơ khi có tài khoản mới
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, username)
  values (new.id, coalesce(new.raw_user_meta_data->>'username', split_part(new.email,'@',1)));
  return new;
end $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- cộng tiền khi cổng thanh toán báo đã nhận đúng nội dung và số tiền
create or replace function public.credit_topup(p_code text, p_amount bigint) returns text
language plpgsql security definer set search_path = public as $$
declare uid uuid;
begin
  update public.topups set status = 'paid', paid_at = now()
   where code = p_code and status = 'pending' and amount = p_amount
   returning user_id into uid;
  if uid is null then
    return 'not_found';
  end if;
  update public.profiles set balance = balance + p_amount where id = uid;
  return 'credited';
end $$;

revoke all on function public.credit_topup(text, bigint) from public, anon, authenticated;
