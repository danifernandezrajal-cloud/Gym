-- Phase 1: accounts and challenges.
-- Clients read through RLS. Every challenge write goes through a function below.

-- New objects are closed to clients until a grant opens them.
alter default privileges for role postgres in schema public revoke all on tables from anon, authenticated;
alter default privileges for role postgres in schema public revoke all on sequences from anon, authenticated;
alter default privileges for role postgres in schema public revoke execute on functions from anon, authenticated;

-- Helpers live here, outside the schemas the API exposes.
create schema private;
revoke all on schema private from public;
grant usage on schema private to authenticated;

-- Tables ---------------------------------------------------------------------

-- The app limits text by visible characters; emoji take several code points,
-- so the limits here are deliberately looser.
create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text not null default '' check (char_length(display_name) <= 80),
  avatar_path text check (avatar_path like id::text || '/%' and char_length(avatar_path) <= 200),
  created_at timestamptz not null default now()
);

create table public.challenges (
  id uuid primary key default gen_random_uuid(),
  -- Null once the creator deletes their account.
  creator_id uuid references public.profiles (id) on delete set null,
  name text not null check (char_length(name) between 1 and 80),
  weekly_target smallint not null check (weekly_target between 3 and 6),
  duration_weeks smallint not null check (duration_weeks in (4, 6, 8, 12)),
  stake text not null check (char_length(stake) between 1 and 300),
  stake_kind text not null check (stake_kind in ('reward', 'forfeit')),
  timezone text not null,
  -- A Monday; the round begins at 00:00 in `timezone`.
  starts_on date not null check (extract(isodow from starts_on) = 1),
  code text not null unique check (code ~ '^[A-HJ-NP-Z2-9]{8}$'),
  cancelled_at timestamptz,
  created_at timestamptz not null default now()
);
create index challenges_creator_id_idx on public.challenges (creator_id);

create table public.challenge_members (
  id uuid primary key default gen_random_uuid(),
  challenge_id uuid not null references public.challenges (id) on delete cascade,
  -- Null once the person deletes their account: friends keep the round as it was.
  user_id uuid references public.profiles (id) on delete set null,
  accepted_rules_at timestamptz not null default now(),
  unique (challenge_id, user_id)
);
create index challenge_members_user_id_idx on public.challenge_members (user_id);

-- Invite codes looked up by each person, to stop guessing.
create table private.invite_lookups (
  user_id uuid not null references auth.users (id) on delete cascade,
  looked_up_at timestamptz not null default now()
);
create index invite_lookups_user_id_idx on private.invite_lookups (user_id, looked_up_at);

alter table public.profiles enable row level security;
alter table public.challenges enable row level security;
alter table public.challenge_members enable row level security;
alter table private.invite_lookups enable row level security;

-- Access helpers. They answer only about the signed-in person. --------------

create function private.is_member(p_challenge_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.challenge_members m
    where m.challenge_id = p_challenge_id and m.user_id = (select auth.uid())
  );
$$;

create function private.shares_challenge_with(p_user_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1
    from public.challenge_members mine
    join public.challenge_members theirs using (challenge_id)
    where mine.user_id = (select auth.uid()) and theirs.user_id::text = p_user_id
  );
$$;

create policy "Read your own profile and your crews' profiles"
  on public.profiles for select to authenticated
  using (id = (select auth.uid()) or private.shares_challenge_with(id::text));

create policy "Edit your own profile"
  on public.profiles for update to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));

create policy "Members read their challenges"
  on public.challenges for select to authenticated
  using (private.is_member(id));

create policy "Members read their crew"
  on public.challenge_members for select to authenticated
  using (private.is_member(challenge_id));

revoke all on public.profiles, public.challenges, public.challenge_members from anon, authenticated;
grant select on public.profiles, public.challenges, public.challenge_members to authenticated;
grant update (display_name, avatar_path) on public.profiles to authenticated;

-- Lifecycle ------------------------------------------------------------------

create function private.has_started(c public.challenges)
returns boolean language sql stable set search_path = '' as $$
  select now() >= (c.starts_on::timestamp at time zone c.timezone);
$$;

-- cancelled, upcoming, not_started (day one came with fewer than 2 people), active or finished.
-- Also readable from the API as a computed column: select=*,challenge_status
create function public.challenge_status(c public.challenges)
returns text language sql stable set search_path = '' as $$
  select case
    when c.cancelled_at is not null then 'cancelled'
    when not private.has_started(c) then 'upcoming'
    when (select count(*) from public.challenge_members m where m.challenge_id = c.id) < 2 then 'not_started'
    when now() >= ((c.starts_on + c.duration_weeks * 7)::timestamp at time zone c.timezone) then 'finished'
    else 'active'
  end;
$$;

create function private.create_profile()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, display_name)
  values (new.id, left(btrim(coalesce(new.raw_user_meta_data ->> 'full_name', new.raw_user_meta_data ->> 'name', '')), 80));
  return new;
end;
$$;
create trigger create_profile after insert on auth.users
  for each row execute function private.create_profile();

-- Deleting an account frees the seat in rounds that haven't begun and cancels the
-- ones that person created. Rounds already running keep an anonymous row.
create function private.release_upcoming_seats()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  update public.challenges c set cancelled_at = now()
  where c.creator_id = old.id and c.cancelled_at is null and not private.has_started(c);

  delete from public.challenge_members m using public.challenges c
  where m.user_id = old.id and c.id = m.challenge_id and not private.has_started(c);
  return old;
end;
$$;
create trigger release_upcoming_seats before delete on public.profiles
  for each row execute function private.release_upcoming_seats();

create function private.require_user()
returns uuid language plpgsql stable set search_path = '' as $$
begin
  if auth.uid() is null then
    raise exception 'not_signed_in' using errcode = '42501';
  end if;
  return auth.uid();
end;
$$;

-- Counts every lookup, found or not: at most 20 per person every 15 minutes.
-- Callers must return normally for an unknown code; raising would undo the count.
create function private.find_invite(p_code text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  v_user uuid := private.require_user();
  v_id uuid;
begin
  perform pg_advisory_xact_lock(hashtextextended('invite:' || v_user::text, 0));
  delete from private.invite_lookups
  where user_id = v_user and looked_up_at < now() - interval '15 minutes';
  if (select count(*) from private.invite_lookups where user_id = v_user) >= 20 then
    raise exception 'too_many_attempts';
  end if;
  insert into private.invite_lookups (user_id) values (v_user);

  select c.id into v_id from public.challenges c where c.code = upper(btrim(p_code));
  return v_id;
end;
$$;

-- API ------------------------------------------------------------------------

create function public.create_challenge(
  p_name text,
  p_weekly_target int,
  p_duration_weeks int,
  p_stake text,
  p_stake_kind text,
  p_timezone text
)
returns public.challenges language plpgsql security definer set search_path = '' as $$
declare
  v_user uuid := private.require_user();
  v_alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; -- 32 letters without look-alikes
  v_bytes bytea;
  v_code text;
  v_today date;
  v_challenge public.challenges;
begin
  if not exists (select 1 from pg_catalog.pg_timezone_names where name = p_timezone) then
    raise exception 'invalid_timezone';
  end if;
  v_today := (now() at time zone p_timezone)::date;

  loop
    v_bytes := extensions.gen_random_bytes(8);
    select string_agg(substr(v_alphabet, get_byte(v_bytes, i) % 32 + 1, 1), '')
      into v_code from generate_series(0, 7) i;

    insert into public.challenges
      (creator_id, name, weekly_target, duration_weeks, stake, stake_kind, timezone, starts_on, code)
    values
      (v_user, btrim(p_name), p_weekly_target, p_duration_weeks, btrim(p_stake), p_stake_kind, p_timezone,
       v_today + (8 - extract(isodow from v_today)::int), v_code)
    on conflict (code) do nothing
    returning * into v_challenge;
    exit when found;
  end loop;

  insert into public.challenge_members (challenge_id, user_id) values (v_challenge.id, v_user);
  return v_challenge;
end;
$$;

-- What an invited person sees before joining. No rows when the code doesn't exist.
create function public.preview_invite(p_code text)
returns table (
  name text,
  inviter_name text,
  weekly_target smallint,
  duration_weeks smallint,
  stake text,
  stake_kind text,
  timezone text,
  starts_on date,
  status text,
  is_full boolean
) language plpgsql security definer set search_path = '' as $$
declare
  v_id uuid := private.find_invite(p_code);
begin
  return query
    select c.name, p.display_name, c.weekly_target, c.duration_weeks, c.stake, c.stake_kind,
           c.timezone, c.starts_on, public.challenge_status(c),
           (select count(*) from public.challenge_members m where m.challenge_id = c.id) >= 8
    from public.challenges c
    left join public.profiles p on p.id = c.creator_id
    where c.id = v_id;
end;
$$;

-- Joining is accepting the rules, which never change after creation.
-- Returns the challenge id, or null when the code doesn't exist.
create function public.join_challenge(p_code text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  v_user uuid := private.require_user();
  v_id uuid := private.find_invite(p_code);
  v_challenge public.challenges;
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
  if (select count(*) from public.challenge_members where challenge_id = v_id) >= 8 then
    raise exception 'challenge_full';
  end if;

  insert into public.challenge_members (challenge_id, user_id) values (v_id, v_user);
  return v_id;
end;
$$;

create function public.leave_challenge(p_challenge_id uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare
  v_user uuid := private.require_user();
  v_challenge public.challenges;
begin
  select * into v_challenge from public.challenges where id = p_challenge_id for update;
  if not found or not private.is_member(p_challenge_id) then
    raise exception 'challenge_not_found';
  end if;
  if v_challenge.creator_id = v_user then
    raise exception 'creator_must_cancel';
  end if;
  if private.has_started(v_challenge) then
    raise exception 'challenge_already_started';
  end if;
  delete from public.challenge_members where challenge_id = p_challenge_id and user_id = v_user;
end;
$$;

create function public.cancel_challenge(p_challenge_id uuid)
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
  if private.has_started(v_challenge) then
    raise exception 'challenge_already_started';
  end if;
  update public.challenges set cancelled_at = coalesce(cancelled_at, now()) where id = p_challenge_id;
end;
$$;

-- Postgres lets everyone run new functions; keep only what signed-in people need.
revoke execute on all functions in schema public, private from public, anon, authenticated;
grant execute on function
  private.is_member(uuid),
  private.shares_challenge_with(text),
  private.has_started(public.challenges),
  public.challenge_status(public.challenges),
  public.create_challenge(text, int, int, text, text, text),
  public.preview_invite(text),
  public.join_challenge(text),
  public.leave_challenge(uuid),
  public.cancel_challenge(uuid)
to authenticated;

-- Profile photos: private, in a folder named after their owner. --------------

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('avatars', 'avatars', false, 2097152, array['image/jpeg', 'image/png', 'image/heic']);

create policy "See your own photo and your crews' photos"
  on storage.objects for select to authenticated
  using (bucket_id = 'avatars' and (
    (storage.foldername(name))[1] = (select auth.uid())::text
    or private.shares_challenge_with((storage.foldername(name))[1])
  ));

create policy "Add your own photo"
  on storage.objects for insert to authenticated
  with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "Replace your own photo"
  on storage.objects for update to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text)
  with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "Delete your own photo"
  on storage.objects for delete to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text);
