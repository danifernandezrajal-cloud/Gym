-- A nudge is private: it reaches only the friend, as a notification, and is no longer posted
-- in the crew's chat. Still one of the ready-made lines, once a day per friend and challenge.

create or replace function public.nudge(p_challenge_id uuid, p_user_id uuid, p_line text)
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
end;
$$;

revoke execute on function public.nudge(uuid, uuid, text) from public, anon;
grant execute on function public.nudge(uuid, uuid, text) to authenticated;
