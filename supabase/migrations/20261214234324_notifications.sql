-- Phase 5: notifications. Triggers and a reminder job queue them; every minute the
-- send-notifications function claims the ones that are due and passes them to Apple.

create extension if not exists pg_cron;
create extension if not exists pg_net;

create table public.push_tokens (
  token text primary key check (token ~ '^[0-9a-f]{32,200}$'),
  user_id uuid not null references public.profiles (id) on delete cascade,
  sandbox boolean not null,
  updated_at timestamptz not null default now()
);
create index push_tokens_user_id_idx on public.push_tokens (user_id);

-- Times are minutes after midnight in the person's timezone. No quiet hours when from = to.
create table public.notification_settings (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  friends boolean not null default true,
  nudges boolean not null default true,
  chat boolean not null default true,
  danger boolean not null default true,
  week boolean not null default true,
  round boolean not null default true,
  reminder_at smallint not null default 1110 check (reminder_at between 0 and 1439),
  quiet_from smallint not null default 1380 check (quiet_from between 0 and 1439),
  quiet_to smallint not null default 480 check (quiet_to between 0 and 1439),
  timezone text not null default 'Europe/Madrid'
);

create table private.outbox (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles (id) on delete cascade,
  challenge_id uuid not null references public.challenges (id) on delete cascade,
  kind text not null check (kind in ('friends', 'nudges', 'chat', 'danger', 'week', 'round')),
  actor_id uuid references public.profiles (id) on delete cascade,
  body text not null,
  -- Stops the same reminder or nudge from being queued twice.
  dedupe_key text unique,
  created_at timestamptz not null default now(),
  -- Also set on the ones that are dropped. Delivery is at most once.
  done_at timestamptz,
  sent boolean not null default false
);
create index outbox_pending_idx on private.outbox (user_id) where done_at is null;
create index outbox_user_id_idx on private.outbox (user_id, challenge_id, kind, done_at);
create index outbox_challenge_id_idx on private.outbox (challenge_id);
create index outbox_actor_id_idx on private.outbox (actor_id);

-- What the sending function has to show to be let in. Only the database knows it.
create table private.sender (secret text not null, url text not null);
insert into private.sender values (
  encode(extensions.gen_random_bytes(32), 'hex'),
  'https://ualbbveupbppxlgviggy.supabase.co/functions/v1/send-notifications'
);

alter table public.push_tokens enable row level security;
alter table public.notification_settings enable row level security;
alter table private.outbox enable row level security;
alter table private.sender enable row level security;
revoke all on public.push_tokens, public.notification_settings from anon, authenticated;

create policy "Read your own notification settings"
  on public.notification_settings for select to authenticated using (user_id = (select auth.uid()));
grant select on public.notification_settings to authenticated;

-- API for the app ------------------------------------------------------------

-- A phone belongs to whoever signed in on it last.
create function public.register_push_token(p_token text, p_sandbox boolean)
returns void language plpgsql security definer set search_path = '' as $$
begin
  insert into public.push_tokens (token, user_id, sandbox) values (lower(p_token), private.require_user(), p_sandbox)
  on conflict (token) do update set user_id = excluded.user_id, sandbox = excluded.sandbox, updated_at = now();
end;
$$;

create function public.remove_push_token(p_token text)
returns void language plpgsql security definer set search_path = '' as $$
begin
  delete from public.push_tokens where token = lower(p_token) and user_id = private.require_user();
end;
$$;

create function public.save_notification_settings(
  p_friends boolean, p_nudges boolean, p_chat boolean, p_danger boolean, p_week boolean, p_round boolean,
  p_reminder_at int, p_quiet_from int, p_quiet_to int, p_timezone text
)
returns void language plpgsql security definer set search_path = '' as $$
begin
  -- A wrong one would break the reminders of everybody.
  if not exists (select 1 from pg_catalog.pg_timezone_names where name = p_timezone) then
    raise exception 'invalid_timezone';
  end if;
  insert into public.notification_settings values
    (private.require_user(), p_friends, p_nudges, p_chat, p_danger, p_week, p_round,
     p_reminder_at, p_quiet_from, p_quiet_to, p_timezone)
  on conflict (user_id) do update set
    friends = excluded.friends, nudges = excluded.nudges, chat = excluded.chat, danger = excluded.danger,
    week = excluded.week, round = excluded.round, reminder_at = excluded.reminder_at,
    quiet_from = excluded.quiet_from, quiet_to = excluded.quiet_to, timezone = excluded.timezone;
end;
$$;

create function private.name_of(p_user_id uuid)
returns text language sql stable set search_path = '' as $$
  select coalesce((select nullif(btrim(display_name), '') from public.profiles where id = p_user_id), 'A friend');
$$;

-- Once a day per friend and challenge.
create function public.nudge(p_challenge_id uuid, p_user_id uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare
  v_user uuid := private.require_user();
begin
  if v_user = p_user_id or not private.is_member(p_challenge_id) or not exists (
    select 1 from public.challenge_members m join public.challenges c on c.id = m.challenge_id
    where m.challenge_id = p_challenge_id and m.user_id = p_user_id and public.challenge_status(c) = 'active'
  ) then
    raise exception 'challenge_not_found';
  end if;
  insert into private.outbox (user_id, challenge_id, kind, actor_id, body, dedupe_key)
  values (p_user_id, p_challenge_id, 'nudges', v_user, private.name_of(v_user) || ' nudged you 👀',
          concat_ws(':', 'nudge', p_challenge_id, v_user, p_user_id, (now() at time zone 'UTC')::date))
  on conflict (dedupe_key) do nothing;
  if not found then
    raise exception 'already_nudged_today';
  end if;
end;
$$;

-- Queueing -------------------------------------------------------------------

create function private.queue_visit()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  v_actor uuid := (select user_id from public.challenge_members where id = new.member_id);
begin
  insert into private.outbox (user_id, challenge_id, kind, actor_id, body)
  select m.user_id, new.challenge_id, 'friends', v_actor, private.name_of(v_actor) || ' checked in'
  from public.challenge_members m
  where m.challenge_id = new.challenge_id and m.user_id <> v_actor;
  return null;
end;
$$;
create trigger queue_visit after insert on public.challenge_visits
  for each row execute function private.queue_visit();

create function private.queue_message()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into private.outbox (user_id, challenge_id, kind, actor_id, body)
  select m.user_id, new.challenge_id, 'chat', new.user_id, private.name_of(new.user_id) || ': ' || left(new.body, 140)
  from public.challenge_members m
  where m.challenge_id = new.challenge_id and m.user_id <> new.user_id;
  return null;
end;
$$;
create trigger queue_message after insert on public.challenge_messages
  for each row execute function private.queue_message();

-- Keyed, so tapping a reaction on and off doesn't repeat it.
create function private.queue_reaction()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into private.outbox (user_id, challenge_id, kind, actor_id, body, dedupe_key)
  select ci.user_id, new.challenge_id, 'chat', new.user_id,
         private.name_of(new.user_id) || ' reacted ' || new.emoji || ' to your photo',
         concat_ws(':', 'reaction', new.challenge_id, new.check_in_id, new.user_id, new.emoji)
  from public.check_ins ci where ci.id = new.check_in_id and ci.user_id <> new.user_id
  on conflict (dedupe_key) do nothing;
  return null;
end;
$$;
create trigger queue_reaction after insert on public.check_in_reactions
  for each row execute function private.queue_reaction();

-- Time-based ones: behind with the week, the week's summary and the end of a round.
create function private.queue_reminders()
returns void language sql security definer set search_path = '' as $$
  with running as (
    select c.id as challenge_id, c.weekly_target, c.starts_on, m.id as member_id, m.user_id,
           now() at time zone c.timezone as here,
           ((now() at time zone c.timezone)::date - c.starts_on) / 7 + 1 as week,
           7 - ((now() at time zone c.timezone)::date - c.starts_on) % 7 as days_left,
           coalesce(s.reminder_at, 1110) as reminder_at,
           (extract(epoch from (now() at time zone coalesce(s.timezone, c.timezone))::time) / 60)::int as minute
    from public.challenges c
    join public.challenge_members m on m.challenge_id = c.id and m.user_id is not null
    left join public.notification_settings s on s.user_id = m.user_id
    where public.challenge_status(c) = 'active'
  ), counted as (
    select r.*, r.weekly_target - (select count(*) from public.challenge_visits v
                                   where v.member_id = r.member_id and v.week = r.week)::int as missing,
           exists (select 1 from public.challenge_visits v
                   where v.member_id = r.member_id and v.day = r.here::date) as went_today
    from running r
  )
  insert into private.outbox (user_id, challenge_id, kind, body, dedupe_key)
  select user_id, challenge_id, 'danger',
         missing || ' more, ' || case days_left when 1 then 'last day' else days_left || ' days left' end,
         concat_ws(':', 'danger', member_id, week)
  from counted
  where missing > 0 and not went_today and days_left between missing and missing + 1
    and minute between reminder_at and reminder_at + 59
  union all
  select user_id, challenge_id, 'week',
         'Week ' || week || ': you ' || least(weekly_target - missing, weekly_target) || '/' || weekly_target,
         concat_ws(':', 'week', member_id, week)
  from counted where days_left = 1 and extract(hour from here) >= 21
  union all
  select m.user_id, c.id, 'round', 'The round is over. See who won.', concat_ws(':', 'round', m.id)
  from public.challenges c join public.challenge_members m on m.challenge_id = c.id and m.user_id is not null
  where c.starts_on + c.duration_weeks * 7 > current_date - 3 and public.challenge_status(c) = 'finished'
  on conflict (dedupe_key) do nothing;
$$;

-- Sending --------------------------------------------------------------------

create function private.is_quiet(s public.notification_settings)
returns boolean language sql stable set search_path = '' as $$
  select case
    when s.quiet_from = s.quiet_to then false
    when s.quiet_from < s.quiet_to then t.minute >= s.quiet_from and t.minute < s.quiet_to
    else t.minute >= s.quiet_from or t.minute < s.quiet_to
  end
  from (select (extract(epoch from (now() at time zone s.timezone)::time) / 60)::int as minute) t;
$$;

-- Takes what is due, one notification per person, challenge and kind, and marks it as done.
create function public.claim_notifications(p_secret text)
returns table (token text, sandbox boolean, title text, body text, kind text, challenge_id uuid)
language plpgsql security definer set search_path = '' as $$
begin
  if not exists (select 1 from private.sender where secret = p_secret) then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  -- Switched off, or too old to matter.
  update private.outbox o set done_at = now()
  where o.done_at is null and (
    o.created_at < now() - interval '18 hours'
    or exists (select 1 from public.notification_settings s
               where s.user_id = o.user_id and not (to_jsonb(s) ->> o.kind)::boolean)
  );
  delete from private.outbox o where o.done_at < now() - interval '100 days';

  return query
  with due as (
    select o.id from private.outbox o
    left join public.notification_settings s on s.user_id = o.user_id
    where o.done_at is null
      and not private.is_quiet(case when s.user_id is null
        then row(o.user_id, true, true, true, true, true, true, 1110, 1380, 480, 'Europe/Madrid')::public.notification_settings
        else s end)
      -- A busy chat arrives grouped, at most every 10 minutes.
      and (o.kind <> 'chat' or not exists (
        select 1 from private.outbox p
        where p.user_id = o.user_id and p.challenge_id = o.challenge_id and p.kind = 'chat'
          and p.sent and p.done_at > now() - interval '10 minutes'))
    for update of o skip locked
  ), claimed as (
    update private.outbox o set done_at = now(), sent = true from due where o.id = due.id
    returning o.*
  ), grouped as (
    select cl.user_id, cl.kind,
           -- A visit counts in every shared challenge but is told once.
           (array_agg(cl.challenge_id order by cl.id desc))[1] as challenge_id,
           (array_agg(cl.body order by cl.id desc))[1] as latest,
           count(*) as items, count(distinct cl.actor_id) as actors,
           (array_agg(cl.actor_id order by cl.id desc))[1] as actor
    from claimed cl
    group by cl.user_id, cl.kind, case when cl.kind = 'friends' then null else cl.challenge_id end
  )
  select t.token, t.sandbox, c.name,
         case
           when g.kind = 'friends' and g.actors > 1 then
             private.name_of(g.actor) || ' and ' || (g.actors - 1) || case when g.actors = 2 then ' other' else ' others' end || ' checked in'
           when g.kind = 'nudges' and g.items > 1 then g.items || ' friends nudged you 👀'
           when g.kind = 'chat' and g.items > 1 then g.items || ' new in the chat'
           else g.latest
         end,
         g.kind, g.challenge_id
  from grouped g
  join public.challenges c on c.id = g.challenge_id
  join public.push_tokens t on t.user_id = g.user_id;
end;
$$;

-- Apple says the app is no longer on that phone.
create function public.drop_push_token(p_secret text, p_token text)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if not exists (select 1 from private.sender where secret = p_secret) then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  delete from public.push_tokens where token = p_token;
end;
$$;

create function private.dispatch_notifications()
returns void language plpgsql security definer set search_path = '' as $$
begin
  perform private.queue_reminders();
  if exists (select 1 from private.outbox where done_at is null) then
    perform net.http_post(url := s.url, body := '{}'::jsonb, headers := jsonb_build_object('x-sender-secret', s.secret))
    from private.sender s;
  end if;
end;
$$;

revoke execute on all functions in schema private from public, anon;
revoke execute on function
  private.name_of(uuid), private.queue_visit(), private.queue_message(), private.queue_reaction(),
  private.queue_reminders(), private.is_quiet(public.notification_settings), private.dispatch_notifications(),
  public.register_push_token(text, boolean), public.remove_push_token(text), public.nudge(uuid, uuid),
  public.save_notification_settings(boolean, boolean, boolean, boolean, boolean, boolean, int, int, int, text),
  public.claim_notifications(text), public.drop_push_token(text, text)
from public, anon, authenticated;
grant execute on function
  public.register_push_token(text, boolean), public.remove_push_token(text), public.nudge(uuid, uuid),
  public.save_notification_settings(boolean, boolean, boolean, boolean, boolean, boolean, int, int, int, text)
to authenticated;
grant execute on function public.claim_notifications(text), public.drop_push_token(text, text) to service_role;

select cron.schedule('send-notifications', '* * * * *', 'select private.dispatch_notifications()');
