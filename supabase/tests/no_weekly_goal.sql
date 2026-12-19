-- A challenge with no weekly goal: whoever goes most wins. Ends in an error so nothing is kept:
-- "ALL_PASSED" is success.
do $$
declare
  ana uuid := gen_random_uuid(); beto uuid := gen_random_uuid();
  c public.challenges; g public.challenges; mon date; r jsonb; new_id uuid; new_code text; t int;
begin
  insert into auth.users (id, email) values (ana, 'ana@example.test'), (beto, 'beto@example.test');
  perform set_config('request.jwt.claims', json_build_object('sub', ana, 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);

  -- No goal is allowed; a goal still has to be 3 to 6
  foreach t in array array[2, 7] loop
    begin
      perform public.create_challenge('x', t, 4, 's', 'forfeit', 'Europe/Madrid');
      raise exception 'SHOULD_HAVE_FAILED: goal %', t;
    exception when check_violation then null; end;
  end loop;
  c := public.create_challenge('Free', null, 4, 'Dinner', 'forfeit', 'Europe/Madrid');
  assert c.weekly_target is null, 'no goal';
  g := public.create_challenge('Goal', 3, 4, 'Dinner', 'forfeit', 'Europe/Madrid');

  perform set_config('request.jwt.claims', json_build_object('sub', beto, 'role', 'authenticated')::text, true);
  assert (select weekly_target from public.preview_invite(c.code)) is null, 'the invite says there is no goal';
  perform public.join_challenge(c.code);
  perform public.join_challenge(g.code);

  -- Same visits in both: Ana 5 in week 1 and 1 in week 2, Beto 3 and 3
  perform set_config('role', 'postgres', true);
  mon := (now() at time zone 'Europe/Madrid')::date - 28;
  update public.challenges set starts_on = mon where id in (c.id, g.id);
  insert into public.challenge_visits (challenge_id, member_id, day, week)
    select x.id, m.id, mon + d, d / 7 + 1
    from (values (c.id), (g.id)) x(id)
    join public.challenge_members m on m.challenge_id = x.id,
    unnest(case m.user_id when ana then array[0,1,2,3,4,7] else array[0,1,2,7,8,9] end) d;
  perform set_config('role', 'authenticated', true);

  -- Without a goal every visit counts: Ana 6, Beto 6, a tie, so nobody wins or pays
  select public.challenge_results(x) into r from public.challenges x where id = c.id;
  assert (r -> 0 ->> 'visits')::int = 6 and (r -> 1 ->> 'visits')::int = 6, r::text;
  assert not (r -> 0 ->> 'won')::boolean and not (r -> 1 ->> 'pays')::boolean, r::text;
  -- With a goal of 3 Ana's extra visits don't count: Ana 4, Beto 6
  select public.challenge_results(x) into r from public.challenges x where id = g.id;
  assert (r -> 0 ->> 'visits')::int = 6 and (r -> 1 ->> 'visits')::int = 4 and (r -> 1 ->> 'pays')::boolean, r::text;

  -- One more for Ana and she wins the challenge with no goal
  perform set_config('role', 'postgres', true);
  insert into public.challenge_visits (challenge_id, member_id, day, week)
    select c.id, m.id, mon + 10, 2 from public.challenge_members m where m.challenge_id = c.id and m.user_id = ana;
  perform set_config('role', 'authenticated', true);
  select public.challenge_results(x) into r from public.challenges x where id = c.id;
  assert (r -> 0 ->> 'visits')::int = 7 and (r -> 0 ->> 'won')::boolean and (r -> 1 ->> 'pays')::boolean, r::text;

  -- The rematch has no goal either
  perform set_config('request.jwt.claims', json_build_object('sub', ana, 'role', 'authenticated')::text, true);
  new_id := public.create_rematch(c.id, 'Coffee', 'forfeit');
  assert (select weekly_target from public.challenges where id = new_id) is null, 'rematch keeps no goal';

  -- Reminders: nobody is behind without a goal, and the week's summary still works
  select code into new_code from public.challenges where id = new_id;
  perform set_config('request.jwt.claims', json_build_object('sub', beto, 'role', 'authenticated')::text, true);
  perform public.join_challenge(new_code);
  perform set_config('role', 'postgres', true);
  update public.challenges set starts_on = (now() at time zone 'Europe/Madrid')::date - 6 where id = new_id;
  assert (select public.challenge_status(x) from public.challenges x where id = new_id) = 'active', 'rematch running';
  perform private.queue_reminders();
  assert not exists (select 1 from private.outbox where challenge_id = new_id and kind = 'danger'), 'no danger';
  assert not exists (select 1 from private.outbox where challenge_id = new_id and kind = 'week' and body like '%/%'),
    'no score out of a goal';
  -- The summary goes out on the week's last evening, from 21:00
  assert extract(hour from now() at time zone 'Europe/Madrid') < 21
    or exists (select 1 from private.outbox where challenge_id = new_id and kind = 'week' and body like 'Week 1: you went 0 times'),
    'summary without a goal';

  raise exception 'ALL_PASSED';
end;
$$;
