-- Whoever creates a challenge picks the day it starts: today or any day in the next 60.
-- It never starts alone: if the day comes with only its creator in, it waits, and starts the day
-- a friend joins. Its creator can also start it early once a friend is in. Weeks are 7 days from
-- the start, whatever weekday that is. Waiting alone for 30 days past its day, it expires.

alter table public.challenges drop constraint challenges_starts_on_check;

-- Started: its day has come and at least two people are in. Rows stay after an account is
-- deleted, so a running crew never drops below two.
create or replace function private.has_started(c public.challenges)
returns boolean language sql stable security definer set search_path = '' as $$
  select now() >= (c.starts_on::timestamp at time zone c.timezone)
     and (select count(*) from public.challenge_members m where m.challenge_id = c.id) >= 2;
$$;

-- cancelled, upcoming (its day hasn't come, or it is waiting for a friend), not_started (it waited
-- alone for 30 days past its day), active or finished.
create or replace function public.challenge_status(c public.challenges)
returns text language sql stable set search_path = '' as $$
  select case
    when c.cancelled_at is not null then 'cancelled'
    when not private.has_started(c) then
      case when now() >= ((c.starts_on + 30)::timestamp at time zone c.timezone) then 'not_started' else 'upcoming' end
    when now() >= ((c.starts_on + c.duration_weeks * 7)::timestamp at time zone c.timezone) then 'finished'
    else 'active'
  end;
$$;

drop function public.create_rematch(uuid, text, text);
drop function public.create_challenge(text, int, int, text, text, text);

-- Without a start day, next Monday, as before.
create function public.create_challenge(
  p_name text,
  p_weekly_target int,
  p_duration_weeks int,
  p_stake text,
  p_stake_kind text,
  p_timezone text,
  p_starts_on date default null
)
returns public.challenges language plpgsql security definer set search_path = '' as $$
declare
  v_user uuid := private.require_user();
  v_alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; -- 32 letters without look-alikes
  v_bytes bytea;
  v_code text;
  v_today date;
  v_starts_on date;
  v_challenge public.challenges;
begin
  if not exists (select 1 from pg_catalog.pg_timezone_names where name = p_timezone) then
    raise exception 'invalid_timezone';
  end if;
  v_today := (now() at time zone p_timezone)::date;
  v_starts_on := coalesce(p_starts_on, v_today + (8 - extract(isodow from v_today)::int));
  if v_starts_on < v_today or v_starts_on > v_today + 60 then
    raise exception 'invalid_start_day';
  end if;

  loop
    v_bytes := extensions.gen_random_bytes(8);
    select string_agg(substr(v_alphabet, get_byte(v_bytes, i) % 32 + 1, 1), '')
      into v_code from generate_series(0, 7) i;

    insert into public.challenges
      (creator_id, name, weekly_target, duration_weeks, stake, stake_kind, timezone, starts_on, code)
    values
      (v_user, btrim(p_name), p_weekly_target, p_duration_weeks, btrim(p_stake), p_stake_kind, p_timezone,
       v_starts_on, v_code)
    on conflict (code) do nothing
    returning * into v_challenge;
    exit when found;
  end loop;

  insert into public.challenge_members (challenge_id, user_id) values (v_challenge.id, v_user);
  return v_challenge;
end;
$$;

-- Same rules and timezone with a new stake. Everyone else joins with its code.
create function public.create_rematch(p_challenge_id uuid, p_stake text, p_stake_kind text, p_starts_on date default null)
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
                                   v_old.timezone, p_starts_on);
  update public.challenges set rematch_of = v_old.id where id = v_new.id;
  return v_new.id;
end;
$$;

-- Joining is accepting the rules, which never change after creation. Joining a challenge whose
-- day has already come starts it today. Returns the challenge id, or null when the code doesn't exist.
create or replace function public.join_challenge(p_code text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  v_user uuid := private.require_user();
  v_id uuid := private.find_invite(p_code);
  v_challenge public.challenges;
  v_today date;
begin
  -- The lock makes simultaneous joins take turns, so the crew can't exceed 8.
  select * into v_challenge from public.challenges where id = v_id for update;
  if not found or private.is_member(v_id) then
    return v_id;
  end if;
  if v_challenge.cancelled_at is not null then
    raise exception 'challenge_cancelled';
  end if;
  if private.has_started(v_challenge) then
    raise exception 'challenge_already_started';
  end if;
  if public.challenge_status(v_challenge) = 'not_started' then
    raise exception 'challenge_expired';
  end if;
  if (select count(*) from public.challenge_members where challenge_id = v_id) >= 8 then
    raise exception 'challenge_full';
  end if;

  insert into public.challenge_members (challenge_id, user_id) values (v_id, v_user);
  v_today := (now() at time zone v_challenge.timezone)::date;
  if v_challenge.starts_on < v_today then
    update public.challenges set starts_on = v_today where id = v_id;
  end if;
  return v_id;
end;
$$;

-- The creator starts it today, once a friend is in.
create function public.start_challenge_now(p_challenge_id uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare
  v_user uuid := private.require_user();
  v_challenge public.challenges;
begin
  select * into v_challenge from public.challenges
  where id = p_challenge_id and creator_id = v_user for update;
  if not found then
    raise exception 'challenge_not_found';
  end if;
  if v_challenge.cancelled_at is not null then
    raise exception 'challenge_cancelled';
  end if;
  if private.has_started(v_challenge) then
    raise exception 'challenge_already_started';
  end if;
  if (select count(*) from public.challenge_members where challenge_id = p_challenge_id) < 2 then
    raise exception 'needs_a_friend';
  end if;
  update public.challenges set starts_on = (now() at time zone v_challenge.timezone)::date
  where id = p_challenge_id;
end;
$$;

-- Postgres lets everyone run new functions; keep only what signed-in people need.
revoke execute on function
  private.has_started(public.challenges),
  public.challenge_status(public.challenges),
  public.create_challenge(text, int, int, text, text, text, date),
  public.create_rematch(uuid, text, text, date),
  public.join_challenge(text),
  public.start_challenge_now(uuid)
from public, anon, authenticated;
grant execute on function
  private.has_started(public.challenges),
  public.challenge_status(public.challenges),
  public.create_challenge(text, int, int, text, text, text, date),
  public.create_rematch(uuid, text, text, date),
  public.join_challenge(text),
  public.start_challenge_now(uuid)
to authenticated;
