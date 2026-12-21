-- A nudge reaches only the friend, as a notification: nothing is posted in the chat.
-- "ALL_PASSED" is success; nothing is kept.
do $$
declare
  ana uuid := gen_random_uuid(); beto uuid := gen_random_uuid();
  c public.challenges; n int; body text;
begin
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
  select count(*) into n from public.challenge_messages where challenge_id = c.id;
  assert n = 0, 'nothing in the chat, got ' || n;

  perform set_config('role', 'postgres', true);
  select o.body into body from private.outbox o where o.user_id = ana and o.kind = 'nudges' and o.challenge_id = c.id;
  assert body = 'Beto 👀 My grandma has more visits than you 👵', 'notification: ' || coalesce(body, 'none');
  select count(*) into n from private.outbox o where o.challenge_id = c.id and o.kind = 'nudges' and o.user_id <> ana;
  assert n = 0, 'only Ana is told, got ' || n;
  perform set_config('role', 'authenticated', true);

  begin
    perform public.nudge(c.id, ana, 'now');
    raise exception 'SHOULD_HAVE_FAILED: second nudge';
  exception when others then assert sqlerrm = 'already_nudged_today', sqlerrm; end;
  begin
    perform public.nudge(c.id, ana, 'something rude');
    raise exception 'SHOULD_HAVE_FAILED: made-up line';
  exception when others then assert sqlerrm = 'invalid_nudge', sqlerrm; end;

  raise exception 'ALL_PASSED';
end $$;
