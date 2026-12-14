-- Phase 2: check-ins. One photo is one visit, and it counts in every running challenge
-- the person is in, at most once per local day in each.

create table public.check_ins (
  -- Chosen by the app before uploading, so a retry can't count twice.
  id uuid primary key,
  user_id uuid not null references public.profiles (id) on delete cascade,
  checked_in_at timestamptz not null default now(),
  caption text check (char_length(caption) between 1 and 300)
);
create index check_ins_user_id_idx on public.check_ins (user_id);

create table public.challenge_visits (
  challenge_id uuid not null references public.challenges (id) on delete cascade,
  member_id uuid not null references public.challenge_members (id) on delete cascade,
  -- Local day in the challenge's timezone.
  day date not null,
  week smallint not null check (week >= 1),
  -- Null once the person deletes their account: the visit still counts, the photo is gone.
  check_in_id uuid references public.check_ins (id) on delete set null,
  primary key (member_id, day)
);
create index challenge_visits_challenge_id_idx on public.challenge_visits (challenge_id);
create index challenge_visits_check_in_id_idx on public.challenge_visits (check_in_id);

alter table public.check_ins enable row level security;
alter table public.challenge_visits enable row level security;

-- Text, so it also answers for file names that aren't a check-in.
create function private.can_see_check_in(p_check_in_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1
    from public.challenge_visits v
    join public.challenge_members me using (challenge_id)
    where v.check_in_id::text = p_check_in_id and me.user_id = (select auth.uid())
  );
$$;

create policy "Read your check-ins and the ones that count in your challenges"
  on public.check_ins for select to authenticated
  using (user_id = (select auth.uid()) or private.can_see_check_in(id::text));

create policy "Members read the visits of their challenges"
  on public.challenge_visits for select to authenticated
  using (private.is_member(challenge_id));

revoke all on public.check_ins, public.challenge_visits from anon, authenticated;
grant select on public.check_ins, public.challenge_visits to authenticated;

-- The photo must already be at check-ins/<user id>/<check-in id>.jpg.
create function public.check_in(p_id uuid, p_caption text default null)
returns void language plpgsql security definer set search_path = '' as $$
declare
  v_user uuid := private.require_user();
  v_active int;
  v_counted int;
begin
  if exists (select 1 from public.check_ins where id = p_id and user_id = v_user) then
    return; -- a retry of one that did arrive
  end if;
  if not exists (
    select 1 from storage.objects
    where bucket_id = 'check-ins' and name = v_user::text || '/' || p_id::text || '.jpg'
  ) then
    raise exception 'photo_missing';
  end if;

  insert into public.check_ins (id, user_id, caption)
  values (p_id, v_user, nullif(btrim(p_caption), ''));

  with running as (
    select c.id as challenge_id, m.id as member_id, c.starts_on,
           (now() at time zone c.timezone)::date as today
    from public.challenge_members m
    join public.challenges c on c.id = m.challenge_id
    where m.user_id = v_user and public.challenge_status(c) = 'active'
  ), counted as (
    insert into public.challenge_visits (challenge_id, member_id, day, week, check_in_id)
    select challenge_id, member_id, today, (today - starts_on) / 7 + 1, p_id from running
    on conflict (member_id, day) do nothing
    returning 1
  )
  select (select count(*) from running), (select count(*) from counted) into v_active, v_counted;

  -- Raising undoes the check-in above.
  if v_active = 0 then
    raise exception 'no_active_challenge';
  elsif v_counted = 0 then
    raise exception 'already_checked_in_today';
  end if;
end;
$$;

revoke execute on function private.can_see_check_in(text), public.check_in(uuid, text) from public, anon, authenticated;
grant execute on function private.can_see_check_in(text), public.check_in(uuid, text) to authenticated;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('check-ins', 'check-ins', false, 3145728, array['image/jpeg']);

create policy "See your check-in photos and your crews'"
  on storage.objects for select to authenticated
  using (bucket_id = 'check-ins' and (
    (storage.foldername(name))[1] = (select auth.uid())::text
    or private.can_see_check_in(split_part(storage.filename(name), '.', 1))
  ));

-- No update policy: a check-in photo can't be swapped afterwards.
create policy "Add your own check-in photo"
  on storage.objects for insert to authenticated
  with check (bucket_id = 'check-ins' and (storage.foldername(name))[1] = (select auth.uid())::text);

-- Needed to delete an account with everything in it. The visit stays, without a photo.
create policy "Delete your own check-in photo"
  on storage.objects for delete to authenticated
  using (bucket_id = 'check-ins' and (storage.foldername(name))[1] = (select auth.uid())::text);
