-- PSA team invites and private team conversations.
-- The functions validate auth.uid() before using SECURITY DEFINER privileges.

create or replace function public.psa_send_team_invite(p_receiver uuid)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_sender uuid := auth.uid();
  v_invite uuid;
begin
  if v_sender is null then raise exception 'AUTH_REQUIRED'; end if;
  if p_receiver is null or p_receiver = v_sender then raise exception 'INVALID_RECEIVER'; end if;

  update public.team_invites
     set status = 'cancelled', responded_at = now()
   where ((sender_id = v_sender and receiver_id = p_receiver)
       or (sender_id = p_receiver and receiver_id = v_sender))
     and status = 'pending'
     and created_at <= now() - interval '2 minutes';

  if exists (
    select 1 from public.team_invites
     where ((sender_id = v_sender and receiver_id = p_receiver)
         or (sender_id = p_receiver and receiver_id = v_sender))
       and status = 'pending'
       and created_at > now() - interval '2 minutes'
  ) then
    raise exception 'INVITE_COOLDOWN';
  end if;

  insert into public.team_invites(sender_id, receiver_id, status)
  values (v_sender, p_receiver, 'pending')
  returning id into v_invite;
  return v_invite;
end;
$$;

create or replace function public.psa_respond_team_invite(p_invite_id uuid, p_accept boolean)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_inv public.team_invites%rowtype;
  v_conversation uuid;
begin
  if v_user is null then raise exception 'AUTH_REQUIRED'; end if;

  select * into v_inv
    from public.team_invites
   where id = p_invite_id and receiver_id = v_user
   for update;

  if not found or v_inv.status <> 'pending' then
    raise exception 'INVITE_NOT_AVAILABLE';
  end if;

  if v_inv.created_at <= now() - interval '2 minutes' then
    update public.team_invites
       set status = 'cancelled', responded_at = now()
     where id = p_invite_id;
    return null;
  end if;

  if not p_accept then
    update public.team_invites
       set status = 'declined', responded_at = now()
     where id = p_invite_id;
    return null;
  end if;

  insert into public.team_conversations default values
  returning id into v_conversation;

  insert into public.team_conversation_members(conversation_id, user_id)
  values (v_conversation, v_inv.sender_id), (v_conversation, v_inv.receiver_id);

  update public.team_invites
     set status = 'accepted',
         responded_at = now(),
         conversation_id = v_conversation
   where id = p_invite_id;

  return v_conversation;
end;
$$;

revoke all on function public.psa_send_team_invite(uuid) from public, anon;
revoke all on function public.psa_respond_team_invite(uuid, boolean) from public, anon;
grant execute on function public.psa_send_team_invite(uuid) to authenticated;
grant execute on function public.psa_respond_team_invite(uuid, boolean) to authenticated;
