-- A nudge can carry one of a few ready-made lines. It is also posted in the crew's chat, so the
-- whole crew sees it (and it shows even before notifications are delivered). Still once a day per
-- friend and challenge. The old nudge without a line stays for older versions of the app.

create function private.nudge_line(p_key text)
returns text language sql immutable set search_path = '' as $$
  select case p_key
    when 'membership' then 'your gym membership misses you 🥲'
    when 'dinner' then 'the dinner bill is getting closer 🍽️'
    when 'sneakers' then 'your sneakers filed a missing person report 👟'
    when 'treadmill' then 'even the treadmill is asking about you'
    when 'losers' then 'we''re saving you a seat at the losers'' table 😂'
    when 'now' then 'gym. Now. No excuses 💪'
  end;
$$;

create function public.nudge(p_challenge_id uuid, p_user_id uuid, p_line text)
returns void language plpgsql security definer set search_path = '' as $$
declare
  v_user uuid := private.require_user();
  v_line text := private.nudge_line(p_line);
begin
  if v_line is null then
    raise exception 'invalid_nudge';
  end if;
  if v_user = p_user_id or not private.is_member(p_challenge_id) or not exists (
    select 1 from public.challenge_members m join public.challenges c on c.id = m.challenge_id
    where m.challenge_id = p_challenge_id and m.user_id = p_user_id and public.challenge_status(c) = 'active'
  ) then
    raise exception 'challenge_not_found';
  end if;
  insert into private.outbox (user_id, challenge_id, kind, actor_id, body, dedupe_key)
  values (p_user_id, p_challenge_id, 'nudges', v_user,
          private.name_of(v_user) || ' 👀 ' || upper(left(v_line, 1)) || substr(v_line, 2),
          concat_ws(':', 'nudge', p_challenge_id, v_user, p_user_id, (now() at time zone 'UTC')::date))
  on conflict (dedupe_key) do nothing;
  if not found then
    raise exception 'already_nudged_today';
  end if;
  insert into public.challenge_messages (id, challenge_id, user_id, body)
  values (gen_random_uuid(), p_challenge_id, v_user, '👀 ' || private.name_of(p_user_id) || ', ' || v_line);
end;
$$;

revoke execute on function private.nudge_line(text), public.nudge(uuid, uuid, text) from public, anon, authenticated;
grant execute on function public.nudge(uuid, uuid, text) to authenticated;
