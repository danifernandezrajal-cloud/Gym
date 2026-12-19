-- A challenge can have no weekly goal: whoever goes most wins. A null weekly_target means that.
-- Results already work: least() ignores the null, so every visit counts, at most one a day.
alter table public.challenges alter column weekly_target drop not null;
alter table public.challenges drop constraint challenges_weekly_target_check;
alter table public.challenges add constraint challenges_weekly_target_check
  check (weekly_target is null or weekly_target between 3 and 6);

-- Same reminders as before. Without a goal nobody is "behind", and the week's summary says how
-- many times the person went instead of a score out of the goal.
create or replace function private.queue_reminders()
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
    select r.*,
           (select count(*) from public.challenge_visits v
            where v.member_id = r.member_id and v.week = r.week)::int as went,
           exists (select 1 from public.challenge_visits v
                   where v.member_id = r.member_id and v.day = r.here::date) as went_today
    from running r
  ), scored as (
    select c.*, c.weekly_target - c.went as missing from counted c
  )
  insert into private.outbox (user_id, challenge_id, kind, body, dedupe_key)
  select user_id, challenge_id, 'danger',
         missing || ' more, ' || case days_left when 1 then 'last day' else days_left || ' days left' end,
         concat_ws(':', 'danger', member_id, week)
  from scored
  where weekly_target is not null and missing > 0 and not went_today and days_left between missing and missing + 1
    and minute between reminder_at and reminder_at + 59
  union all
  select user_id, challenge_id, 'week',
         case when weekly_target is null
           then 'Week ' || week || ': you went ' || went || case went when 1 then ' time' else ' times' end
           else 'Week ' || week || ': you ' || least(went, weekly_target) || '/' || weekly_target
         end,
         concat_ws(':', 'week', member_id, week)
  from scored where days_left = 1 and extract(hour from here) >= 21
  union all
  select m.user_id, c.id, 'round', 'The round is over. See who won.', concat_ws(':', 'round', m.id)
  from public.challenges c join public.challenge_members m on m.challenge_id = c.id and m.user_id is not null
  where c.starts_on + c.duration_weeks * 7 > current_date - 3 and public.challenge_status(c) = 'finished'
  on conflict (dedupe_key) do nothing;
$$;
