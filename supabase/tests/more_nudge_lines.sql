-- Every line the app offers exists on the server, and a new one reads well in the chat.
-- "ALL_PASSED" is success; nothing is kept.
do $$
declare
  ana uuid := gen_random_uuid(); beto uuid := gen_random_uuid();
  c public.challenges; body text;
begin
  assert (select bool_and(private.nudge_line(k) is not null) from unnest(array['membership', 'dinner', 'sneakers', 'treadmill', 'losers', 'now', 'couch', 'wallet', 'ghost', 'rain', 'proof', 'mirror', 'crown', 'snail', 'series', 'clock', 'believe', 'grandma', 'bag', 'alarm']) k), 'every line';
  assert (select count(distinct private.nudge_line(k)) from unnest(array['membership', 'dinner', 'sneakers', 'treadmill', 'losers', 'now', 'couch', 'wallet', 'ghost', 'rain', 'proof', 'mirror', 'crown', 'snail', 'series', 'clock', 'believe', 'grandma', 'bag', 'alarm']) k) = 20, 'all different';
  assert private.nudge_line('something rude') is null, 'made-up line';

  insert into auth.users (id, email, raw_user_meta_data) values
    (ana, 'ana@example.test', '{"name":"Ana"}'), (beto, 'beto@example.test', '{"name":"Beto"}');
  update public.profiles set display_name = 'Ana' where id = ana;
  update public.profiles set display_name = 'Beto' where id = beto;
  perform set_config('role', 'authenticated', true);
  perform set_config('request.jwt.claims', json_build_object('sub', beto, 'role', 'authenticated')::text, true);
  c := public.create_challenge('One', 3, 4, 'Dinner', 'forfeit', 'Europe/Madrid');
  perform set_config('request.jwt.claims', json_build_object('sub', ana, 'role', 'authenticated')::text, true);
  perform public.join_challenge(c.code);
  perform set_config('role', 'postgres', true);
  update public.challenges set starts_on = (now() at time zone 'Europe/Madrid')::date - 1 where id = c.id;
  perform set_config('role', 'authenticated', true);
  perform set_config('request.jwt.claims', json_build_object('sub', beto, 'role', 'authenticated')::text, true);

  perform public.nudge(c.id, ana, 'grandma');
  select m.body into body from public.challenge_messages m where m.challenge_id = c.id;
  assert body = '👀 Ana, my grandma has more visits than you 👵', 'chat: ' || coalesce(body, 'none');
  perform set_config('role', 'postgres', true);
  select o.body into body from private.outbox o where o.user_id = ana and o.kind = 'nudges' and o.challenge_id = c.id;
  assert body = 'Beto 👀 My grandma has more visits than you 👵', 'notification: ' || coalesce(body, 'none');

  raise exception 'ALL_PASSED';
end $$;
