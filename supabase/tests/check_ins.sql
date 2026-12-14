-- Ana and Beto share a running challenge, Carla is an outsider.
-- Ends in an error so nothing is kept: "ALL_PASSED" is success.
do $$
declare
  ana uuid := gen_random_uuid(); beto uuid := gen_random_uuid(); carla uuid := gen_random_uuid();
  c public.challenges; second public.challenges;
  v uuid := gen_random_uuid(); w uuid := gen_random_uuid();
  today date := (now() at time zone 'Europe/Madrid')::date;
  stmt text;
begin
  insert into auth.users (id, email) values
    (ana, 'ana@example.test'), (beto, 'beto@example.test'), (carla, 'carla@example.test');
  perform set_config('request.jwt.claims', json_build_object('sub', ana, 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);
  c := public.create_challenge('One', 4, 8, 'Dinner', 'forfeit', 'Europe/Madrid');
  second := public.create_challenge('Two', 3, 4, 'Coffee', 'forfeit', 'Europe/Madrid');
  perform set_config('request.jwt.claims', json_build_object('sub', beto, 'role', 'authenticated')::text, true);
  perform public.join_challenge(c.code);
  perform public.join_challenge(second.code);

  -- No photo, then no running challenge
  perform set_config('request.jwt.claims', json_build_object('sub', ana, 'role', 'authenticated')::text, true);
  begin
    perform public.check_in(v);
    raise exception 'SHOULD_HAVE_FAILED: no photo';
  exception when others then assert sqlerrm = 'photo_missing', sqlerrm; end;
  insert into storage.objects (bucket_id, name) values ('check-ins', ana || '/' || v || '.jpg');
  begin
    perform public.check_in(v);
    raise exception 'SHOULD_HAVE_FAILED: not started';
  exception when others then assert sqlerrm = 'no_active_challenge', sqlerrm; end;

  -- Both running, in their second week
  perform set_config('role', 'postgres', true);
  update public.challenges set starts_on = date_trunc('week', today)::date - 7 where id in (c.id, second.id);
  perform set_config('role', 'authenticated', true);

  -- Counts once in each, and a retry adds nothing
  perform public.check_in(v, '  Made it ');
  perform public.check_in(v, 'again');
  assert (select count(*) from public.check_ins) = 1, 'one check-in';
  assert (select caption from public.check_ins where id = v) = 'Made it', 'caption trimmed';
  assert (select count(*) from public.challenge_visits) = 2, 'counts in both challenges';
  assert (select bool_and(week = 2 and day = today) from public.challenge_visits), 'week and day from the server';

  -- A second one the same day leaves nothing behind
  insert into storage.objects (bucket_id, name) values ('check-ins', ana || '/' || w || '.jpg');
  begin
    perform public.check_in(w);
    raise exception 'SHOULD_HAVE_FAILED: twice in a day';
  exception when others then assert sqlerrm = 'already_checked_in_today', sqlerrm; end;
  assert (select count(*) from public.check_ins) = 1, 'rejected check-in not kept';

  foreach stmt in array array[
    format('insert into public.check_ins (id, user_id) values (gen_random_uuid(), %L)', ana),
    format('update public.check_ins set checked_in_at = now() - interval ''1 day'' where id = %L', v),
    format('delete from public.challenge_visits where check_in_id = %L', v),
    format('insert into storage.objects (bucket_id, name) values (''check-ins'', %L)', beto || '/x.jpg'),
    -- Same check-in under another name: its photo is final
    format('insert into storage.objects (bucket_id, name) values (''check-ins'', %L)', ana || '/' || v || '.b.jpg')
  ] loop
    begin
      execute stmt;
      raise exception 'SHOULD_HAVE_FAILED: %', stmt;
    exception when insufficient_privilege then null;
    end;
  end loop;

  -- Beto sees the visit and its photo, but not the rejected one
  perform set_config('request.jwt.claims', json_build_object('sub', beto, 'role', 'authenticated')::text, true);
  assert (select count(*) from public.challenge_visits) = 2 and (select count(*) from public.check_ins) = 1, 'crew sees it';
  assert (select count(*) from storage.objects where bucket_id = 'check-ins') = 1, 'crew sees only the counted photo';
  begin
    perform public.check_in(v);
    raise exception 'SHOULD_HAVE_FAILED: using a friend''s photo';
  exception when others then assert sqlerrm = 'photo_missing', sqlerrm; end;

  -- Carla sees nothing
  perform set_config('request.jwt.claims', json_build_object('sub', carla, 'role', 'authenticated')::text, true);
  assert (select count(*) from public.challenge_visits) = 0 and (select count(*) from public.check_ins) = 0
     and (select count(*) from storage.objects) = 0, 'outsider sees nothing';

  -- Ana deletes her account: friends keep the count, without her check-in
  perform set_config('request.jwt.claims', json_build_object('sub', ana, 'role', 'authenticated')::text, true);
  perform public.delete_account();
  perform set_config('request.jwt.claims', json_build_object('sub', beto, 'role', 'authenticated')::text, true);
  assert (select count(*) from public.challenge_visits where check_in_id is null) = 2, 'counts kept';
  assert (select count(*) from public.check_ins) = 0, 'check-in gone';

  -- Signed out
  perform set_config('request.jwt.claims', '{"role":"anon"}', true);
  perform set_config('role', 'anon', true);
  foreach stmt in array array['select * from public.check_ins', 'select * from public.challenge_visits',
                              'select public.check_in(gen_random_uuid())'] loop
    begin
      execute stmt;
      raise exception 'SHOULD_HAVE_FAILED: signed out: %', stmt;
    exception when insufficient_privilege then null;
    end;
  end loop;
  raise exception 'ALL_PASSED';
end;
$$;
