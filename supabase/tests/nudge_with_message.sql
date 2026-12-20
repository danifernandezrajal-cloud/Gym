-- A nudge with a ready-made line: queued for the friend, posted in the chat, once a day.
-- "ALL_PASSED" is success; nothing is kept.
do $$
declare
  ana uuid := gen_random_uuid(); beto uuid := gen_random_uuid(); dora uuid := gen_random_uuid();
  c public.challenges; n int; body text;
begin
  insert into auth.users (id, email, raw_user_meta_data) values
    (ana, 'ana@example.test', '{"name":"Ana"}'), (beto, 'beto@example.test', '{"name":"Beto"}'),
    (dora, 'dora@example.test', '{"name":"Dora"}');
  update public.profiles set display_name = 'Ana' where id = ana;
  update public.profiles set display_name = 'Beto' where id = beto;
  perform set_config('role', 'authenticated', true);
  perform set_config('request.jwt.claims', json_build_object('sub', beto, 'role', 'authenticated')::text, true);
  c := public.create_challenge('One', 3, 4, 'Dinner', 'forfeit', 'Europe/Madrid');
  perform set_config('request.jwt.claims', json_build_object('sub', ana, 'role', 'authenticated')::text, true);
  perform public.join_challenge(c.code);
  perform set_config('request.jwt.claims', json_build_object('sub', beto, 'role', 'authenticated')::text, true);

  -- Not running yet: nobody to nudge
  begin
    perform public.nudge(c.id, ana, 'dinner');
    raise exception 'SHOULD_HAVE_FAILED: not running';
  exception when others then assert sqlerrm = 'challenge_not_found', sqlerrm; end;

  perform set_config('role', 'postgres', true);
  update public.challenges set starts_on = (now() at time zone 'Europe/Madrid')::date - 1 where id = c.id;
  perform set_config('role', 'authenticated', true);

  begin
    perform public.nudge(c.id, ana, 'something rude');
    raise exception 'SHOULD_HAVE_FAILED: made-up line';
  exception when others then assert sqlerrm = 'invalid_nudge', sqlerrm; end;
  begin
    perform public.nudge(c.id, beto, 'dinner');
    raise exception 'SHOULD_HAVE_FAILED: nudge yourself';
  exception when others then assert sqlerrm = 'challenge_not_found', sqlerrm; end;
  begin
    perform public.nudge(c.id, dora, 'dinner');
    raise exception 'SHOULD_HAVE_FAILED: nudge an outsider';
  exception when others then assert sqlerrm = 'challenge_not_found', sqlerrm; end;

  perform public.nudge(c.id, ana, 'dinner');
  select m.body into body from public.challenge_messages m where m.challenge_id = c.id;
  assert body = '👀 Ana, the dinner bill is getting closer 🍽️', 'chat: ' || coalesce(body, 'none');
  assert (select user_id from public.challenge_messages where challenge_id = c.id) = beto, 'posted by Beto';

  perform set_config('role', 'postgres', true);
  select o.body into body from private.outbox o where o.user_id = ana and o.kind = 'nudges' and o.challenge_id = c.id;
  assert body = 'Beto 👀 The dinner bill is getting closer 🍽️', 'notification: ' || coalesce(body, 'none');
  perform set_config('role', 'authenticated', true);

  -- Once a day, whatever the line; the old way counts too
  begin
    perform public.nudge(c.id, ana, 'now');
    raise exception 'SHOULD_HAVE_FAILED: second nudge';
  exception when others then assert sqlerrm = 'already_nudged_today', sqlerrm; end;
  begin
    perform public.nudge(c.id, ana);
    raise exception 'SHOULD_HAVE_FAILED: old nudge the same day';
  exception when others then assert sqlerrm = 'already_nudged_today', sqlerrm; end;
  select count(*) into n from public.challenge_messages where challenge_id = c.id;
  assert n = 1, 'a refused nudge posts nothing, got ' || n;

  -- Every line exists
  perform set_config('role', 'postgres', true);
  assert (select bool_and(private.nudge_line(k) is not null)
          from unnest(array['membership', 'dinner', 'sneakers', 'treadmill', 'losers', 'now']) k), 'six lines';

  raise exception 'ALL_PASSED';
end $$;
