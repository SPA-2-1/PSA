create or replace function public.credit_topup(p_code text, p_amount bigint, p_event_id bigint)
returns text
language plpgsql
security definer
set search_path = public
as $function$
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

  if v_inserted_event is null then
    return 'duplicate';
  end if;

  update public.wallet_topups
     set status = 'approved', reviewed_at = now()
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
$function$;

revoke all on function public.credit_topup(text, bigint, bigint) from public, anon, authenticated;
grant execute on function public.credit_topup(text, bigint, bigint) to service_role;

revoke all on function public.create_topup(bigint) from public, anon;
grant execute on function public.create_topup(bigint) to authenticated;

revoke all on function public.psa_wallet_balance() from public, anon;
grant execute on function public.psa_wallet_balance() to authenticated;
