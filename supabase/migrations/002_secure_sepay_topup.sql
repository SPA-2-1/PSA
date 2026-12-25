-- PSA: secure SePay top-ups on the existing wallet_topups ledger.
-- Run after 001_psa_wallet.sql.

create table if not exists public.sepay_webhook_events (
  event_id bigint primary key,
  payment_code text not null,
  transfer_amount bigint not null check (transfer_amount > 0),
  received_at timestamptz not null default now()
);
alter table public.sepay_webhook_events enable row level security;
revoke all on public.sepay_webhook_events from public, anon, authenticated;
grant all on public.sepay_webhook_events to service_role;

create unique index if not exists wallet_topups_transfer_note_uidx
  on public.wallet_topups(transfer_note);
create unique index if not exists wallet_transactions_reference_id_uidx
  on public.wallet_transactions(reference_id);

revoke insert, update, delete on public.wallet_topups from anon, authenticated;
revoke insert, update, delete on public.wallet_transactions from anon, authenticated;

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
  if v_user_id is null then raise exception 'authentication_required'; end if;
  if p_amount is null or p_amount < 10000 or p_amount > 50000000 then
    raise exception 'invalid_amount';
  end if;

  v_code := 'PSA' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 12));
  insert into public.wallet_topups(user_id, amount, transfer_note, status)
  values (v_user_id, p_amount, v_code, 'pending');

  return jsonb_build_object('code', v_code, 'amount', p_amount, 'status', 'pending');
end;
$$;
revoke all on function public.create_topup(bigint) from public, anon;
grant execute on function public.create_topup(bigint) to authenticated;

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
  v_topup_id uuid;
  v_inserted_event bigint;
begin
  if p_code is null or p_amount is null or p_amount <= 0 or p_event_id is null then
    return 'invalid_event';
  end if;

  insert into public.sepay_webhook_events(event_id, payment_code, transfer_amount)
  values (p_event_id, p_code, p_amount)
  on conflict (event_id) do nothing
  returning event_id into v_inserted_event;

  if v_inserted_event is null then return 'duplicate'; end if;

  update public.wallet_topups
     set status = 'paid', reviewed_at = now()
   where transfer_note = p_code
     and status = 'pending'
     and amount = p_amount
   returning user_id, id into v_user_id, v_topup_id;

  if v_user_id is null then
    delete from public.sepay_webhook_events where event_id = p_event_id;
    return 'not_found';
  end if;

  insert into public.wallet_transactions(user_id, type, amount, reference_id)
  values (v_user_id, 'topup', p_amount, v_topup_id);

  return 'credited';
end;
$$;
revoke all on function public.credit_topup(text, bigint, bigint) from public, anon, authenticated;
grant execute on function public.credit_topup(text, bigint, bigint) to service_role;
