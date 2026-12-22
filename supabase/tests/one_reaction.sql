-- One reaction per person and photo. Ends in an error so nothing is kept: "ALL_PASSED" is success.
do $$
declare
  ana uuid := gen_random_uuid(); beto uuid := gen_random_uuid(); dora uuid := gen_random_uuid();
  v uuid := gen_random_uuid(); c public.challenges;
begin
  insert into auth.users (id, email) values (ana, 'ana@example.test'), (beto, 'beto@example.test'), (dora, 'dora@example.test');
  perform set_config('request.jwt.claims', json_build_object('sub', ana, 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);
  c := public.create_challenge('Crew', 4, 4, 'Loser buys dinner', 'forfeit', 'Europe/Madrid', null);
  perform set_config('request.jwt.claims', json_build_object('sub', beto, 'role', 'authenticated')::text, true);
  perform public.join_challenge(c.code);
  perform set_config('role', 'postgres', true);
  insert into public.check_ins (id, user_id) values (v, ana);
  insert into public.challenge_visits (challenge_id, member_id, day, week, check_in_id)
    select c.id, id, (now() at time zone 'Europe/Madrid')::date, 1, v
    from public.challenge_members where challenge_id = c.id and user_id = ana;
  perform set_config('role', 'authenticated', true);

  -- Ana's own reaction isn't touched when Beto changes his
  perform set_config('request.jwt.claims', json_build_object('sub', ana, 'role', 'authenticated')::text, true);
  insert into public.check_in_reactions (challenge_id, check_in_id, emoji) values (c.id, v, '💪');
  perform set_config('request.jwt.claims', json_build_object('sub', beto, 'role', 'authenticated')::text, true);
  insert into public.check_in_reactions (challenge_id, check_in_id, emoji) values (c.id, v, '🔥');
  insert into public.check_in_reactions (challenge_id, check_in_id, emoji) values (c.id, v, '👏');
  assert (select array_agg(emoji) from public.check_in_reactions where check_in_id = v and user_id = beto) = array['👏'], 'the last one stays';
  insert into public.check_in_reactions (challenge_id, check_in_id, emoji) values (c.id, v, '👏');
  assert (select count(*) from public.check_in_reactions where check_in_id = v and user_id = beto) = 1, 'the same one again';
  assert (select array_agg(emoji) from public.check_in_reactions where check_in_id = v and user_id = ana) = array['💪'], 'others keep theirs';

  -- Taking it back still works
  delete from public.check_in_reactions where check_in_id = v and emoji = '👏';
  assert (select count(*) from public.check_in_reactions where check_in_id = v) = 1, 'taken back';

  -- Someone outside can't react, nor pretend to be somebody else
  perform set_config('request.jwt.claims', json_build_object('sub', dora, 'role', 'authenticated')::text, true);
  begin
    insert into public.check_in_reactions (challenge_id, check_in_id, emoji) values (c.id, v, '😂');
    raise exception 'SHOULD_HAVE_FAILED: outsider';
  exception when insufficient_privilege then null; end;
  begin
    insert into public.check_in_reactions (challenge_id, check_in_id, emoji, user_id) values (c.id, v, '😂', ana);
    raise exception 'SHOULD_HAVE_FAILED: as someone else';
  exception when insufficient_privilege then null; end;

  -- Ana heard about it once, and never about her own
  perform set_config('role', 'postgres', true);
  assert (select count(*) from private.outbox where challenge_id = c.id and body like '% reacted %') = 1, 'one notification';
  assert (select array_agg(emoji) from public.check_in_reactions where check_in_id = v) = array['💪'], 'untouched by the outsider';

  raise exception 'ALL_PASSED';
end;
$$;
