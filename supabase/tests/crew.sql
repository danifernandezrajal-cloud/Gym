-- Chat, reactions, results and rematch. Ends in an error so nothing is kept: "ALL_PASSED" is success.
do $$
declare
  ana uuid := gen_random_uuid(); beto uuid := gen_random_uuid(); carla uuid := gen_random_uuid(); dora uuid := gen_random_uuid();
  c public.challenges; v uuid := gen_random_uuid(); msg uuid := gen_random_uuid();
  mon date; r jsonb; new_id uuid; new_code text; stmt text;
begin
  insert into auth.users (id, email) values (ana, 'ana@example.test'), (beto, 'beto@example.test'),
    (carla, 'carla@example.test'), (dora, 'dora@example.test');
  perform set_config('request.jwt.claims', json_build_object('sub', ana, 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);
  c := public.create_challenge('One', 3, 4, 'Dinner', 'forfeit', 'Europe/Madrid');
  assert (select public.challenge_results(x) from public.challenges x where id = c.id) is null, 'no results before the end';
  perform set_config('request.jwt.claims', json_build_object('sub', beto, 'role', 'authenticated')::text, true);
  perform public.join_challenge(c.code);
  perform set_config('request.jwt.claims', json_build_object('sub', carla, 'role', 'authenticated')::text, true);
  perform public.join_challenge(c.code);

  -- Ana went 5 times in week 1 (3 count) and once in week 2; Beto 3 + 2; Carla once
  perform set_config('role', 'postgres', true);
  mon := date_trunc('week', now() at time zone 'Europe/Madrid')::date - 28;
  update public.challenges set starts_on = mon where id = c.id;
  insert into public.check_ins (id, user_id) values (v, ana);
  insert into public.challenge_visits (challenge_id, member_id, day, week, check_in_id)
    select c.id, m.id, mon + d, d / 7 + 1, case when m.user_id = ana and d = 0 then v end
    from public.challenge_members m, unnest(case m.user_id when ana then array[0,1,2,3,4,7]
      when beto then array[0,1,2,7,8] else array[0] end) d where m.challenge_id = c.id;
  perform set_config('role', 'authenticated', true);

  -- Chat
  perform set_config('request.jwt.claims', json_build_object('sub', beto, 'role', 'authenticated')::text, true);
  insert into public.challenge_messages (id, challenge_id, body) values (msg, c.id, 'Hola');
  insert into public.check_in_reactions (challenge_id, check_in_id, emoji) values (c.id, v, '🔥');
  perform set_config('request.jwt.claims', json_build_object('sub', ana, 'role', 'authenticated')::text, true);
  assert (select user_id from public.challenge_messages where id = msg) = beto, 'author from the server';
  assert (select count(*) from public.check_in_reactions) = 1, 'crew sees the reaction';
  delete from public.challenge_messages where id = msg;
  delete from public.check_in_reactions;
  assert (select count(*) from public.challenge_messages) = 1 and (select count(*) from public.check_in_reactions) = 1,
    'nobody deletes what others wrote';
  foreach stmt in array array[
    format('insert into public.challenge_messages (id, challenge_id, body, user_id) values (gen_random_uuid(), %L, ''x'', %L)', c.id, beto),
    format('insert into public.challenge_messages (id, challenge_id, body, created_at) values (gen_random_uuid(), %L, ''x'', now())', c.id),
    format('update public.challenge_messages set body = ''x'' where id = %L', msg),
    format('insert into public.check_in_reactions (challenge_id, check_in_id, emoji) values (%L, gen_random_uuid(), ''🔥'')', c.id)
  ] loop
    begin
      execute stmt;
      raise exception 'SHOULD_HAVE_FAILED: %', stmt;
    exception when insufficient_privilege then null;
    end;
  end loop;

  -- Results: 4, 5 and 1
  select public.challenge_results(x) into r from public.challenges x where id = c.id;
  assert (select string_agg(e ->> 'visits', ',') from jsonb_array_elements(r) e) = '5,4,1', r::text;
  assert (select array_agg(m.user_id) from jsonb_array_elements(r) e join public.challenge_members m
          on m.id = (e ->> 'member_id')::uuid where (e ->> 'won')::boolean) = array[beto], 'Beto wins';
  assert (select array_agg(m.user_id) from jsonb_array_elements(r) e join public.challenge_members m
          on m.id = (e ->> 'member_id')::uuid where (e ->> 'pays')::boolean) = array[carla], 'Carla pays';

  -- Dora, an outsider, sees and does nothing
  perform set_config('request.jwt.claims', json_build_object('sub', dora, 'role', 'authenticated')::text, true);
  assert (select count(*) from public.challenge_messages) = 0 and (select count(*) from public.check_in_reactions) = 0, 'outsider';
  begin
    insert into public.challenge_messages (id, challenge_id, body) values (gen_random_uuid(), c.id, 'x');
    raise exception 'SHOULD_HAVE_FAILED: outsider writes';
  exception when insufficient_privilege then null; end;
  begin
    perform public.create_rematch(c.id, 'Coffee', 'forfeit');
    raise exception 'SHOULD_HAVE_FAILED: outsider rematch';
  exception when others then assert sqlerrm = 'challenge_not_found', sqlerrm; end;

  -- Rematch: one at a time, and the others find its code
  perform set_config('request.jwt.claims', json_build_object('sub', carla, 'role', 'authenticated')::text, true);
  new_id := public.create_rematch(c.id, 'Coffee', 'forfeit');
  -- It starts today, not next Monday; alone it waits for a friend
  assert (select starts_on = (now() at time zone 'Europe/Madrid')::date and public.challenge_status(x) = 'upcoming'
          from public.challenges x where id = new_id), 'rematch starts today, waiting for a friend';
  perform set_config('request.jwt.claims', json_build_object('sub', ana, 'role', 'authenticated')::text, true);
  begin
    perform public.create_rematch(c.id, 'Coffee', 'forfeit');
    raise exception 'SHOULD_HAVE_FAILED: second rematch';
  exception when others then assert sqlerrm = 'rematch_exists', sqlerrm; end;
  select public.rematch_code(x) into new_code from public.challenges x where id = c.id;
  -- Once a friend joins, it is on
  assert public.join_challenge(new_code) = new_id, 'joins the rematch';
  assert (select public.challenge_status(x) = 'active' and weekly_target = 3 and stake = 'Coffee' and rematch_of = c.id
          from public.challenges x where id = new_id), 'same rules, new stake, running straight away';
  perform set_config('request.jwt.claims', json_build_object('sub', dora, 'role', 'authenticated')::text, true);
  assert public.rematch_code(c) is null, 'outsider gets no code';

  -- Carla deletes her account: nobody left behind wins or pays wrongly
  perform set_config('request.jwt.claims', json_build_object('sub', carla, 'role', 'authenticated')::text, true);
  perform public.delete_account();
  perform set_config('request.jwt.claims', json_build_object('sub', ana, 'role', 'authenticated')::text, true);
  select public.challenge_results(x) into r from public.challenges x where id = c.id;
  assert jsonb_array_length(r) = 3 and not (r -> 2 ->> 'pays')::boolean and (r -> 1 ->> 'pays')::boolean, r::text;
  raise exception 'ALL_PASSED';
end;
$$;
