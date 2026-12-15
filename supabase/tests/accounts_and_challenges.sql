-- Access and lifecycle checks with two members (Ana, Beto) and an outsider (Carla).
-- It ALWAYS ends in an error so nothing is kept: "ALL_PASSED" is success.
do $$
declare
  ana uuid := gen_random_uuid();
  beto uuid := gen_random_uuid();
  carla uuid := gen_random_uuid();
  extra uuid;
  c public.challenges;
  solo public.challenges;
  n int;
  r record;
  stmt text;
begin
  insert into auth.users (id, email, raw_user_meta_data) values
    (ana, 'ana@example.test', '{"full_name":"Ana"}'),
    (beto, 'beto@example.test', '{"name":"Beto"}'),
    (carla, 'carla@example.test', '{}');
  assert (select display_name from public.profiles where id = ana) = 'Ana', 'profile created from sign-in name';
  assert (select display_name from public.profiles where id = carla) = '', 'profile created without a name';

  -- Ana creates
  perform set_config('request.jwt.claims', json_build_object('sub', ana, 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);
  c := public.create_challenge('  Madrid Grind ', 4, 8, 'Loser buys dinner', 'forfeit', 'Europe/Madrid');
  assert c.name = 'Madrid Grind' and length(c.code) = 8, 'created';
  assert c.starts_on > (now() at time zone 'Europe/Madrid')::date
     and c.starts_on <= (now() at time zone 'Europe/Madrid')::date + 7
     and extract(isodow from c.starts_on) = 1, 'starts next Monday';
  assert public.challenge_status(c) = 'upcoming', 'upcoming';
  insert into storage.objects (bucket_id, name) values ('avatars', ana || '/me.jpg');

  foreach stmt in array array[
    'select public.create_challenge(''x'', 7, 8, ''s'', ''forfeit'', ''Europe/Madrid'')',
    'select public.create_challenge(''x'', 4, 5, ''s'', ''forfeit'', ''Europe/Madrid'')',
    'select public.create_challenge(''  '', 4, 8, ''s'', ''forfeit'', ''Europe/Madrid'')',
    'select public.create_challenge(''x'', 4, 8, ''s'', ''forfeit'', ''Mars/Base'')',
    'select public.create_challenge(null, 4, 8, ''s'', ''forfeit'', ''Europe/Madrid'')',
    format('insert into public.challenge_members (challenge_id, user_id) values (%L, %L)', c.id, beto),
    format('update public.challenges set stake = ''x'' where id = %L', c.id),
    format('delete from public.challenges where id = %L', c.id),
    format('update public.profiles set id = %L where id = %L', carla, ana),
    format('update public.profiles set avatar_path = %L where id = %L', beto || '/x.jpg', ana),
    format('insert into storage.objects (bucket_id, name) values (''avatars'', %L)', beto || '/x.jpg'),
    format('select public.leave_challenge(%L)', c.id),
    'select * from private.invite_lookups',
    'select private.find_invite(''AAAAAAAA'')'
  ] loop
    begin
      execute stmt;
      raise exception 'SHOULD_HAVE_FAILED: %', stmt;
    exception when others then
      if sqlerrm like 'SHOULD_HAVE_FAILED%' then raise; end if;
    end;
  end loop;

  -- Carla, outside, sees nothing
  perform set_config('request.jwt.claims', json_build_object('sub', carla, 'role', 'authenticated')::text, true);
  assert (select count(*) from public.challenges) = 0, 'outsider: challenges';
  assert (select count(*) from public.challenge_members) = 0, 'outsider: members';
  assert (select count(*) from public.profiles) = 1, 'outsider: only own profile';
  assert (select count(*) from storage.objects) = 0, 'outsider: photos';
  update public.profiles set display_name = 'hacked' where id = ana;
  get diagnostics n = row_count;
  assert n = 0, 'outsider cannot edit others';
  begin
    perform public.cancel_challenge(c.id);
    raise exception 'SHOULD_HAVE_FAILED: outsider cancels';
  exception when others then
    assert sqlerrm = 'challenge_not_found', sqlerrm;
  end;

  -- Beto previews, joins (twice is harmless) and sees the crew
  perform set_config('request.jwt.claims', json_build_object('sub', beto, 'role', 'authenticated')::text, true);
  select * into r from public.preview_invite(lower(c.code) || ' ');
  assert r.name = 'Madrid Grind' and r.inviter_name = 'Ana' and r.status = 'upcoming' and not r.is_full, 'preview';
  assert (select count(*) from public.challenges) = 0, 'a preview gives no access';
  assert public.join_challenge('ZZZZZZZZ') is null, 'unknown code';
  assert public.join_challenge(c.code) = c.id and public.join_challenge(c.code) = c.id, 'join is idempotent';
  assert (select count(*) from public.challenges) = 1, 'member sees the challenge';
  assert (select count(*) from public.challenge_members) = 2, 'member sees the crew';
  assert (select count(*) from public.profiles) = 2, 'member sees crew profiles';
  assert (select count(*) from storage.objects) = 1, 'member sees crew photos';
  begin
    perform public.cancel_challenge(c.id);
    raise exception 'SHOULD_HAVE_FAILED: member cancels';
  exception when others then
    assert sqlerrm = 'challenge_not_found', sqlerrm;
  end;
  perform public.leave_challenge(c.id);
  assert (select count(*) from public.challenges) = 0, 'leaving removes access';
  perform public.join_challenge(c.code);

  -- Full at 8
  for i in 1..6 loop
    extra := gen_random_uuid();
    perform set_config('role', 'postgres', true);
    insert into auth.users (id, email) values (extra, i || '@example.test');
    perform set_config('request.jwt.claims', json_build_object('sub', extra, 'role', 'authenticated')::text, true);
    perform set_config('role', 'authenticated', true);
    perform public.join_challenge(c.code);
  end loop;
  perform set_config('request.jwt.claims', json_build_object('sub', carla, 'role', 'authenticated')::text, true);
  begin
    perform public.join_challenge(c.code);
    raise exception 'SHOULD_HAVE_FAILED: ninth person';
  exception when others then
    assert sqlerrm = 'challenge_full', sqlerrm;
  end;

  -- Guessing codes is cut off after 20
  for i in 1..20 loop perform * from public.preview_invite('ZZZZZZZZ'); end loop;
  begin
    perform * from public.preview_invite(c.code);
    raise exception 'SHOULD_HAVE_FAILED: 21st lookup';
  exception when others then
    assert sqlerrm = 'too_many_attempts', sqlerrm;
  end;

  -- A solo challenge waits for a friend, and expires 30 days past its day; a cancelled one can't be joined
  solo := public.create_challenge('Solo', 3, 4, 'Coffee', 'reward', 'America/New_York');
  perform set_config('role', 'postgres', true);
  update public.challenges set starts_on = starts_on - 14 where id in (c.id, solo.id);
  select * into c from public.challenges where id = c.id;
  select * into solo from public.challenges where id = solo.id;
  assert public.challenge_status(solo) = 'upcoming', 'solo waits for a friend';
  update public.challenges set starts_on = starts_on - 30 where id = solo.id;
  select * into solo from public.challenges where id = solo.id;
  assert public.challenge_status(solo) = 'not_started', 'solo expires';
  assert public.challenge_status(c) = 'active', 'active with a crew';
  delete from private.invite_lookups;

  -- Once started: nobody joins, leaves or cancels
  perform set_config('role', 'authenticated', true);
  begin
    perform public.join_challenge(c.code);
    raise exception 'SHOULD_HAVE_FAILED: late join';
  exception when others then
    assert sqlerrm = 'challenge_already_started', sqlerrm;
  end;
  perform set_config('request.jwt.claims', json_build_object('sub', beto, 'role', 'authenticated')::text, true);
  begin
    perform public.leave_challenge(c.id);
    raise exception 'SHOULD_HAVE_FAILED: late leave';
  exception when others then
    assert sqlerrm = 'challenge_already_started', sqlerrm;
  end;
  perform set_config('request.jwt.claims', json_build_object('sub', ana, 'role', 'authenticated')::text, true);
  begin
    perform public.cancel_challenge(c.id);
    raise exception 'SHOULD_HAVE_FAILED: late cancel';
  exception when others then
    assert sqlerrm = 'challenge_already_started', sqlerrm;
  end;

  -- Ana cancels an upcoming one; Beto can no longer join
  solo := public.create_challenge('Cancelled', 3, 4, 'Coffee', 'reward', 'Europe/Madrid');
  perform public.cancel_challenge(solo.id);
  perform set_config('request.jwt.claims', json_build_object('sub', beto, 'role', 'authenticated')::text, true);
  begin
    perform public.join_challenge(solo.code);
    raise exception 'SHOULD_HAVE_FAILED: join cancelled';
  exception when others then
    assert sqlerrm = 'challenge_cancelled', sqlerrm;
  end;

  -- Deleting Ana's account: running round keeps 8 rows, her upcoming one is cancelled
  perform set_config('request.jwt.claims', json_build_object('sub', ana, 'role', 'authenticated')::text, true);
  solo := public.create_challenge('Upcoming', 3, 4, 'Coffee', 'reward', 'Europe/Madrid');
  perform set_config('role', 'postgres', true);
  delete from auth.users where id = ana;
  assert (select count(*) from public.challenge_members where challenge_id = c.id) = 8, 'history kept';
  assert (select count(*) from public.challenge_members where challenge_id = c.id and user_id is null) = 1, 'anonymous';
  assert (select cancelled_at is not null from public.challenges where id = solo.id), 'upcoming cancelled';
  assert (select count(*) from public.challenge_members where challenge_id = solo.id) = 0, 'seat released';

  -- Signed out: nothing
  perform set_config('request.jwt.claims', '{"role":"anon"}', true);
  perform set_config('role', 'anon', true);
  foreach stmt in array array[
    'select * from public.profiles', 'select * from public.challenges', 'select * from public.challenge_members',
    format('select * from public.preview_invite(%L)', c.code),
    'select public.create_challenge(''x'', 4, 8, ''s'', ''forfeit'', ''Europe/Madrid'')'
  ] loop
    begin
      execute stmt;
      raise exception 'SHOULD_HAVE_FAILED: signed out: %', stmt;
    exception when insufficient_privilege then null;
    end;
  end loop;

  raise exception 'ALL_PASSED';
end;
$$;
