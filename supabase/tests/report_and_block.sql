-- Reporting hides that thing from the reporter; blocking hides a person's messages and photos
-- and their notifications, while their visits still count. "ALL_PASSED" is success; nothing is kept.
do $$
declare
  ana uuid := gen_random_uuid(); beto uuid := gen_random_uuid(); carla uuid := gen_random_uuid();
  stranger uuid := gen_random_uuid();
  c public.challenges; other public.challenges;
  m1 uuid := gen_random_uuid(); m2 uuid := gen_random_uuid(); m3 uuid := gen_random_uuid(); mine uuid := gen_random_uuid();
  photo uuid := gen_random_uuid(); n int; before int; t text;
begin
  insert into auth.users (id, email, raw_user_meta_data) values
    (ana, 'ana@example.test', '{"name":"Ana"}'), (beto, 'beto@example.test', '{"name":"Beto"}'),
    (carla, 'carla@example.test', '{"name":"Carla"}'), (stranger, 'stranger@example.test', '{"name":"Zoe"}');
  update public.profiles set display_name = 'Beto' where id = beto;
  perform set_config('role', 'authenticated', true);
  perform set_config('request.jwt.claims', json_build_object('sub', ana, 'role', 'authenticated')::text, true);
  c := public.create_challenge('One', 3, 4, 'Dinner', 'forfeit', 'Europe/Madrid');
  perform set_config('request.jwt.claims', json_build_object('sub', stranger, 'role', 'authenticated')::text, true);
  other := public.create_challenge('Two', 3, 4, 'Dinner', 'forfeit', 'Europe/Madrid');
  perform set_config('request.jwt.claims', json_build_object('sub', beto, 'role', 'authenticated')::text, true);
  perform public.join_challenge(c.code);
  insert into public.challenge_messages (id, challenge_id, body) values (m1, c.id, 'rude thing');
  insert into public.challenge_messages (id, challenge_id, body) values (m2, c.id, 'hello');
  perform set_config('request.jwt.claims', json_build_object('sub', carla, 'role', 'authenticated')::text, true);
  perform public.join_challenge(c.code);
  perform set_config('role', 'postgres', true);
  update public.challenges set starts_on = (now() at time zone 'Europe/Madrid')::date - 1 where id = c.id;
  insert into public.check_ins (id, user_id) values (photo, beto);
  insert into public.challenge_visits (challenge_id, member_id, day, week, check_in_id)
  select c.id, m.id, (now() at time zone 'Europe/Madrid')::date, 1, photo
  from public.challenge_members m where m.challenge_id = c.id and m.user_id = beto;

  -- Ana reports one message: it's gone for her, not for the others.
  perform set_config('role', 'authenticated', true);
  perform set_config('request.jwt.claims', json_build_object('sub', ana, 'role', 'authenticated')::text, true);
  insert into public.challenge_messages (id, challenge_id, body) values (mine, c.id, 'mine');
  select count(*) into n from public.challenge_messages where challenge_id = c.id;
  assert n = 3, 'Ana sees three messages, got ' || n;
  perform public.report('message', m1, 'abusive');
  select count(*) into n from public.challenge_messages where challenge_id = c.id;
  assert n = 2, 'the reported one is hidden for Ana, got ' || n;
  perform set_config('request.jwt.claims', json_build_object('sub', carla, 'role', 'authenticated')::text, true);
  select count(*) into n from public.challenge_messages where challenge_id = c.id;
  assert n = 3, 'Carla still sees it, got ' || n;

  -- Bad reports.
  perform set_config('request.jwt.claims', json_build_object('sub', ana, 'role', 'authenticated')::text, true);
  begin perform public.report('message', mine, 'spam'); raise exception 'SHOULD_HAVE_FAILED: own message';
  exception when others then assert sqlerrm = 'not_found', sqlerrm; end;
  begin perform public.report('message', m2, 'because'); raise exception 'SHOULD_HAVE_FAILED: reason';
  exception when others then assert sqlerrm = 'invalid_report', sqlerrm; end;
  begin perform public.report('person', stranger, 'spam'); raise exception 'SHOULD_HAVE_FAILED: stranger';
  exception when others then assert sqlerrm = 'not_found', sqlerrm; end;
  begin insert into public.blocks (blocked_id) values (stranger); raise exception 'SHOULD_HAVE_FAILED: block stranger';
  exception when others then assert sqlerrm like '%row-level security%', sqlerrm; end;

  -- Ana blocks Beto: his messages and photo go, his visit still counts.
  perform set_config('role', 'postgres', true);
  select count(*) into before from private.outbox where user_id = ana and actor_id = beto;
  perform set_config('role', 'authenticated', true);
  select count(*) into n from public.check_ins where id = photo;
  assert n = 1, 'Ana sees the photo before blocking';
  insert into public.blocks (blocked_id) values (beto);
  select count(*) into n from public.challenge_messages where challenge_id = c.id;
  assert n = 1, 'only her own message is left, got ' || n;
  select count(*) into n from public.check_ins where id = photo;
  assert n = 0, 'his photo is hidden';
  select count(*) into n from public.challenge_visits where challenge_id = c.id;
  assert n = 1, 'his visit still counts';
  begin perform public.report('photo', photo, 'sexual'); raise exception 'SHOULD_HAVE_FAILED: hidden photo';
  exception when others then assert sqlerrm = 'not_found', sqlerrm; end;

  -- Beto can't see who blocked him, and nothing he does reaches Ana.
  perform set_config('request.jwt.claims', json_build_object('sub', beto, 'role', 'authenticated')::text, true);
  select count(*) into n from public.blocks;
  assert n = 0, 'Beto sees no blocks, got ' || n;
  select count(*) into n from public.check_ins where id = photo;
  assert n = 1, 'Beto sees his own photo';
  insert into public.challenge_messages (id, challenge_id, body) values (m3, c.id, 'still here');
  begin perform public.nudge(c.id, ana, 'now');
  exception when others then assert sqlerrm = 'already_nudged_today', sqlerrm; end;
  perform public.report('person', carla, 'other');
  perform set_config('role', 'postgres', true);
  select count(*) into n from private.outbox where user_id = ana and actor_id = beto;
  assert n = before, 'nothing new from Beto queued for Ana, got ' || (n - before);
  select count(*) into n from private.outbox where user_id = carla and actor_id = beto and kind = 'chat';
  assert n = 1, 'Carla still hears from Beto, got ' || n;
  select r.body into t from private.reports r where r.target_id = m1;
  assert t = 'rude thing', 'the report keeps a copy: ' || coalesce(t, 'none');
  select count(*) into n from private.reports where reporter_id in (ana, beto);
  assert n = 2, 'two reports, got ' || n;

  -- Unblocking brings his messages back, but not the one Ana reported.
  perform set_config('role', 'authenticated', true);
  perform set_config('request.jwt.claims', json_build_object('sub', ana, 'role', 'authenticated')::text, true);
  delete from public.blocks where blocked_id = beto;
  select count(*) into n from public.challenge_messages where challenge_id = c.id;
  assert n = 3, 'mine, hello and still here, got ' || n;
  select count(*) into n from public.check_ins where id = photo;
  assert n = 1, 'the photo is back';

  raise exception 'ALL_PASSED';
end $$;
