-- A rematch carries on straight away: without a day, it starts today in the round's timezone
-- instead of next Monday. It still never starts alone: it begins the day the first friend joins.
create or replace function public.create_rematch(p_challenge_id uuid, p_stake text, p_stake_kind text, p_starts_on date default null)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  v_old public.challenges;
  v_new public.challenges;
begin
  perform private.require_user();
  -- The lock stops two people from creating two rematches at once.
  select * into v_old from public.challenges where id = p_challenge_id for update;
  if not found or not private.is_member(p_challenge_id) then
    raise exception 'challenge_not_found';
  end if;
  if public.challenge_status(v_old) <> 'finished' then
    raise exception 'challenge_not_finished';
  end if;
  if exists (select 1 from public.challenges r
             where r.rematch_of = v_old.id and public.challenge_status(r) in ('upcoming', 'active')) then
    raise exception 'rematch_exists';
  end if;
  v_new := public.create_challenge(v_old.name, v_old.weekly_target, v_old.duration_weeks, p_stake, p_stake_kind,
                                   v_old.timezone, coalesce(p_starts_on, (now() at time zone v_old.timezone)::date));
  update public.challenges set rematch_of = v_old.id where id = v_new.id;
  return v_new.id;
end;
$$;
