-- The stake is what the winner gets, what last place owes, or both, in the crew's own words.
-- `stake` stays as the whole sentence, for older apps and for challenges made before this.
alter table public.challenges
  add column winner_stake text check (char_length(winner_stake) between 1 and 120),
  add column loser_stake text check (char_length(loser_stake) between 1 and 120);

drop function public.create_rematch(uuid, text, text, date);
drop function public.create_challenge(text, int, int, text, text, text, date);

-- With either part, the sentence is made here, so it always says the same as the parts.
create function public.create_challenge(
  p_name text,
  p_weekly_target int,
  p_duration_weeks int,
  p_stake text,
  p_stake_kind text,
  p_timezone text,
  p_starts_on date default null,
  p_winner_stake text default null,
  p_loser_stake text default null
)
returns public.challenges language plpgsql security definer set search_path = '' as $$
declare
  v_user uuid := private.require_user();
  v_alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; -- 32 letters without look-alikes
  v_winner text := nullif(btrim(p_winner_stake), '');
  v_loser text := nullif(btrim(p_loser_stake), '');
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
      (creator_id, name, weekly_target, duration_weeks, stake, stake_kind, timezone, starts_on, code,
       winner_stake, loser_stake)
    values
      (v_user, btrim(p_name), p_weekly_target, p_duration_weeks,
       coalesce(nullif(concat_ws(' · ', 'Winner: ' || v_winner, 'Last place: ' || v_loser), ''), btrim(p_stake)),
       p_stake_kind, p_timezone, v_starts_on, v_code, v_winner, v_loser)
    on conflict (code) do nothing
    returning * into v_challenge;
    exit when found;
  end loop;

  insert into public.challenge_members (challenge_id, user_id) values (v_challenge.id, v_user);
  return v_challenge;
end;
$$;

create function public.create_rematch(
  p_challenge_id uuid,
  p_stake text,
  p_stake_kind text,
  p_starts_on date default null,
  p_winner_stake text default null,
  p_loser_stake text default null
)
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
                                   v_old.timezone, coalesce(p_starts_on, (now() at time zone v_old.timezone)::date),
                                   p_winner_stake, p_loser_stake);
  update public.challenges set rematch_of = v_old.id where id = v_new.id;
  return v_new.id;
end;
$$;

revoke execute on function
  public.create_challenge(text, int, int, text, text, text, date, text, text),
  public.create_rematch(uuid, text, text, date, text, text) from public, anon;
grant execute on function
  public.create_challenge(text, int, int, text, text, text, date, text, text),
  public.create_rematch(uuid, text, text, date, text, text) to authenticated;
