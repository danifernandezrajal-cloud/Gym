-- Choosing the start day. Ana creates, Beto joins.
-- Ends in an error so nothing is kept: "ALL_PASSED" is success.
do $$
declare
  ana uuid := gen_random_uuid(); beto uuid := gen_random_uuid();
  today date := (now() at time zone 'Europe/Madrid')::date;
  c public.challenges; later public.challenges; old public.challenges; d date;
begin
  insert into auth.users (id, email) values (ana, 'ana@example.test'), (beto, 'beto@example.test');
  perform set_config('request.jwt.claims', json_build_object('sub', ana, 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);

  -- Only today to 60 days ahead; without a day, next Monday
  foreach d in array array[today - 1, today + 61] loop
    begin
      perform public.create_challenge('x', 4, 4, 's', 'forfeit', 'Europe/Madrid', d);
      raise exception 'SHOULD_HAVE_FAILED: day %', d;
    exception when others then assert sqlerrm = 'invalid_start_day', sqlerrm; end;
  end loop;
  c := public.create_challenge('Default', 4, 4, 's', 'forfeit', 'Europe/Madrid');
  assert extract(isodow from c.starts_on) = 1 and c.starts_on > today, 'default is next Monday';

  -- Today, alone: it waits. A friend joins: it starts today
  c := public.create_challenge('Today', 4, 4, 'Dinner', 'forfeit', 'Europe/Madrid', today);
  assert c.starts_on = today, 'starts today';
  assert public.challenge_status(c) = 'upcoming', 'alone, it waits';
  begin
    perform public.start_challenge_now(c.id);
    raise exception 'SHOULD_HAVE_FAILED: start alone';
  exception when others then assert sqlerrm = 'needs_a_friend', sqlerrm; end;
  perform set_config('request.jwt.claims', json_build_object('sub', beto, 'role', 'authenticated')::text, true);
  perform public.join_challenge(c.code);
  select * into c from public.challenges where id = c.id;
  assert public.challenge_status(c) = 'active', 'starts when a friend joins';

  -- Its day passed while alone: joining starts it today, with full weeks from today
  perform set_config('request.jwt.claims', json_build_object('sub', ana, 'role', 'authenticated')::text, true);
  old := public.create_challenge('Waited', 4, 4, 'Dinner', 'forfeit', 'Europe/Madrid', today);
  perform set_config('role', 'postgres', true);
  update public.challenges set starts_on = today - 10 where id = old.id;
  perform set_config('role', 'authenticated', true);
  perform set_config('request.jwt.claims', json_build_object('sub', beto, 'role', 'authenticated')::text, true);
  perform public.join_challenge(old.code);
  select * into old from public.challenges where id = old.id;
  assert old.starts_on = today and public.challenge_status(old) = 'active', 'moved to today';

  -- A later day: only Ana starts it early, and only once Beto is in
  perform set_config('request.jwt.claims', json_build_object('sub', ana, 'role', 'authenticated')::text, true);
  later := public.create_challenge('Later', 3, 4, 'Coffee', 'reward', 'Europe/Madrid', today + 5);
  perform set_config('request.jwt.claims', json_build_object('sub', beto, 'role', 'authenticated')::text, true);
  perform public.join_challenge(later.code);
  begin
    perform public.start_challenge_now(later.id);
    raise exception 'SHOULD_HAVE_FAILED: friend starts';
  exception when others then assert sqlerrm = 'challenge_not_found', sqlerrm; end;
  perform set_config('request.jwt.claims', json_build_object('sub', ana, 'role', 'authenticated')::text, true);
  perform public.start_challenge_now(later.id);
  select * into later from public.challenges where id = later.id;
  assert later.starts_on = today and public.challenge_status(later) = 'active', 'started early';
  begin
    perform public.start_challenge_now(later.id);
    raise exception 'SHOULD_HAVE_FAILED: start twice';
  exception when others then assert sqlerrm = 'challenge_already_started', sqlerrm; end;

  -- Expired: nobody joins
  old := public.create_challenge('Expired', 4, 4, 'Dinner', 'forfeit', 'Europe/Madrid', today);
  perform set_config('role', 'postgres', true);
  update public.challenges set starts_on = today - 31 where id = old.id;
  delete from private.invite_lookups;
  perform set_config('role', 'authenticated', true);
  perform set_config('request.jwt.claims', json_build_object('sub', beto, 'role', 'authenticated')::text, true);
  begin
    perform public.join_challenge(old.code);
    raise exception 'SHOULD_HAVE_FAILED: join expired';
  exception when others then assert sqlerrm = 'challenge_expired', sqlerrm; end;

  raise exception 'ALL_PASSED';
end $$;
