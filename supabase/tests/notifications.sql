-- What gets queued, grouped, held back and who may ask. "ALL_PASSED" is success; nothing is kept.
do $$
declare
  ana uuid := gen_random_uuid(); beto uuid := gen_random_uuid(); carla uuid := gen_random_uuid(); dora uuid := gen_random_uuid();
  c public.challenges; v uuid := gen_random_uuid(); s text; r record; stmt text; n int;
  today date := (now() at time zone 'Europe/Madrid')::date;
  minute int := (extract(epoch from (now() at time zone 'Europe/Madrid')::time) / 60)::int;
  days_left int := 8 - extract(isodow from (now() at time zone 'Europe/Madrid'))::int;
  target int := least(greatest(8 - extract(isodow from (now() at time zone 'Europe/Madrid'))::int, 3), 6);
begin
  select secret into s from private.sender;
  update private.outbox set done_at = now() where done_at is null;
  insert into auth.users (id, email, raw_user_meta_data) values
    (ana, 'ana@example.test', '{"name":"Ana"}'), (beto, 'beto@example.test', '{"name":"Beto"}'),
    (carla, 'carla@example.test', '{"name":"Carla"}'), (dora, 'dora@example.test', '{"name":"Dora"}');
  perform set_config('request.jwt.claims', json_build_object('sub', beto, 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);
  c := public.create_challenge('One', target, 4, 'Dinner', 'forfeit', 'Europe/Madrid');
  -- Carla: no quiet hours, reminder right now
  perform set_config('request.jwt.claims', json_build_object('sub', carla, 'role', 'authenticated')::text, true);
  perform public.join_challenge(c.code);
  perform public.save_notification_settings(true, true, true, true, true, true, minute, 0, 0, 'Europe/Madrid');
  perform public.register_push_token(repeat('cc', 32), true);
  -- Ana: no quiet hours either, no chat, reminder far from now
  perform set_config('request.jwt.claims', json_build_object('sub', ana, 'role', 'authenticated')::text, true);
  perform public.join_challenge(c.code);
  perform public.save_notification_settings(true, true, false, true, true, true, (minute + 720) % 1440, 0, 0, 'Europe/Madrid');
  perform public.register_push_token(repeat('AA', 32), false);
  begin
    perform public.save_notification_settings(true, true, true, true, true, true, 0, 0, 0, 'Mars/Base');
    raise exception 'SHOULD_HAVE_FAILED: timezone';
  exception when others then assert sqlerrm = 'invalid_timezone', sqlerrm; end;
  assert (select count(*) from public.notification_settings) = 1, 'only your own settings';

  -- Running since this week; Carla is exactly as far behind as the reminder wants
  perform set_config('role', 'postgres', true);
  update public.challenges set starts_on = date_trunc('week', today)::date where id = c.id;
  insert into public.challenge_visits (challenge_id, member_id, day, week)
    select c.id, m.id, date_trunc('week', today)::date + d, 1
    from public.challenge_members m, generate_series(0, target - least(days_left, target) - 1) d
    where m.challenge_id = c.id and m.user_id = carla;
  update private.outbox set done_at = now() where done_at is null;
  perform private.queue_reminders();
  perform private.queue_reminders();
  select count(*) into n from private.outbox where user_id = carla and kind = 'danger' and done_at is null;
  assert n = 1, 'one reminder for Carla, got ' || n;
  assert not exists (select 1 from private.outbox where user_id = ana and kind = 'danger'), 'not yet for Ana';
  update private.outbox set done_at = now() where done_at is null;

  -- Ana checks in today, Beto writes twice, reacts and nudges Carla
  insert into public.check_ins (id, user_id) values (v, ana);
  insert into public.challenge_visits (challenge_id, member_id, day, week, check_in_id)
    select c.id, id, today, 1, v from public.challenge_members where challenge_id = c.id and user_id = ana;
  perform set_config('role', 'authenticated', true);
  perform set_config('request.jwt.claims', json_build_object('sub', beto, 'role', 'authenticated')::text, true);
  insert into public.challenge_messages (id, challenge_id, body) values (gen_random_uuid(), c.id, 'Hola'), (gen_random_uuid(), c.id, 'Venga');
  insert into public.check_in_reactions (challenge_id, check_in_id, emoji) values (c.id, v, '🔥');
  perform public.nudge(c.id, carla);
  begin
    perform public.nudge(c.id, carla);
    raise exception 'SHOULD_HAVE_FAILED: second nudge';
  exception when others then assert sqlerrm = 'already_nudged_today', sqlerrm; end;
  begin
    perform public.nudge(c.id, dora);
    raise exception 'SHOULD_HAVE_FAILED: nudge an outsider';
  exception when others then assert sqlerrm = 'challenge_not_found', sqlerrm; end;
  foreach stmt in array array['select * from public.push_tokens', 'select * from private.outbox', 'select * from private.sender',
    'select public.claim_notifications(''x'')', 'select public.drop_push_token(''x'', ''y'')', 'select private.dispatch_notifications()'] loop
    begin
      execute stmt;
      raise exception 'SHOULD_HAVE_FAILED: %', stmt;
    exception when insufficient_privilege then null;
    end;
  end loop;

  -- The sender: wrong secret, then one notification per kind
  perform set_config('role', 'service_role', true);
  begin
    perform public.claim_notifications('wrong');
    raise exception 'SHOULD_HAVE_FAILED: wrong secret';
  exception when insufficient_privilege then null; end;
  create temp table got on commit drop as select * from public.claim_notifications(s);
  assert (select string_agg(kind || '=' || body, ' | ' order by kind) from got where token = repeat('cc', 32))
    = 'chat=2 new in the chat | friends=Ana checked in | nudges=Beto nudged you 👀',
    (select string_agg(kind || '=' || body, ' | ' order by kind) from got where token = repeat('cc', 32));
  assert (select bool_and(title = 'One' and sandbox) from got where token = repeat('cc', 32)), 'title and server';
  assert not exists (select 1 from got where token = repeat('aa', 32)), 'Ana turned chat off';
  assert (select count(*) from public.claim_notifications(s)) = 0, 'nothing twice';

  -- Quiet hours hold it back instead of dropping it
  perform set_config('role', 'postgres', true);
  update public.notification_settings set quiet_from = minute, quiet_to = (minute + 60) % 1440 where user_id = carla;
  insert into private.outbox (user_id, challenge_id, kind, body) values (carla, c.id, 'round', 'Over');
  assert (select count(*) from public.claim_notifications(s)) = 0, 'quiet';
  update public.notification_settings set quiet_from = 0, quiet_to = 0 where user_id = carla;
  assert (select count(*) from public.claim_notifications(s)) = 1, 'sent afterwards';

  -- Another account on the same phone takes it over
  perform set_config('role', 'authenticated', true);
  perform public.register_push_token(repeat('cc', 32), true);
  perform set_config('role', 'postgres', true);
  assert (select user_id from public.push_tokens where token = repeat('cc', 32)) = beto, 'phone changes hands';
  raise exception 'ALL_PASSED';
end;
$$;
