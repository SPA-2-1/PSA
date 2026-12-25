-- PSA: harden top-ups and make SePay credits idempotent.
-- Run after 001_psa_wallet.sql in Supabase SQL Editor.

create table if not exists public.sepay_webhook_events (
  event_id bigint primary key,
  payment_code text not null,
  transfer_amount bigint not null check (transfer_amount > 0),
  received_at timestamptz not null default now()
);

alter table public.sepay_webhook_events enable row level security;
revoke all on public.sepay_webhook_events from anon, authenticated;
grant all on public.sepay_webhook_events to service_role;

-- Clients may read their own top-ups, but cannot directly insert or mutate them.
drop policy if exists "tạo lệnh nạp của mình" on public.topups;
revoke insert, update, delete on public.topups from anon, authenticated;
grant select on public.topups to authenticated;

create or replace function public.create_topup(p_amount bigint)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user_id uuid := auth.uid();
  v_code text;
begin
  if v_user_id is null then
    raise exception 'authentication_required';
  end if;
  if p_amount is null or p_amount < 10000 or p_amount > 50000000 then
    raise exception 'invalid_amount';
  end if;

  v_code := 'PSA' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 12));
  insert into public.topups(user_id, amount, code)
  values (v_user_id, p_amount, v_code);

  return jsonb_build_object(
    'code', v_code,
    'amount', p_amount,
    'status', 'pending'
  );
end;
$$;

revoke all on function public.create_topup(bigint) from public, anon;
grant execute on function public.create_topup(bigint) to authenticated;

-- Only the service-role webhook can call this function. A SePay event ID is
-- recorded once, and balance credit + top-up settlement happen atomically.
drop function if exists public.credit_topup(text, bigint);
create or replace function public.credit_topup(
  p_code text,
  p_amount bigint,
  p_event_id bigint
) returns text
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user_id uuid;
  v_inserted_event bigint;
begin
  if p_code is null or p_amount is null or p_amount <= 0 or p_event_id is null then
    return 'invalid_event';
  end if;

  insert into public.sepay_webhook_events(event_id, payment_code, transfer_amount)
  values (p_event_id, p_code, p_amount)
  on conflict (event_id) do nothing
  returning event_id into v_inserted_event;

  if v_inserted_event is null then
    return 'duplicate';
  end if;

  update public.topups
     set status = 'paid', paid_at = now()
   where code = p_code
     and status = 'pending'
     and amount = p_amount
   returning user_id into v_user_id;

  if v_user_id is null then
    delete from public.sepay_webhook_events where event_id = p_event_id;
    return 'not_found';
  end if;

  update public.profiles
     set balance = balance + p_amount
   where id = v_user_id;

  return 'credited';
end;
$$;

revoke all on function public.credit_topup(text, bigint, bigint) from public, anon, authenticated;
grant execute on function public.credit_topup(text, bigint, bigint) to service_role;
