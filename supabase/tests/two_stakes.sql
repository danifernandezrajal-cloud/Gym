-- What the winner gets and what last place owes. Ends in an error so nothing is kept:
-- "ALL_PASSED" is success.
do $$
declare
  ana uuid := gen_random_uuid(); beto uuid := gen_random_uuid();
  c public.challenges; r public.challenges; new_id uuid;
begin
  insert into auth.users (id, email) values (ana, 'ana@example.test'), (beto, 'beto@example.test');
  perform set_config('request.jwt.claims', json_build_object('sub', ana, 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);

  -- An older app sends only the sentence, by name as the API does
  c := public.create_challenge(p_name => 'Old', p_weekly_target => 4, p_duration_weeks => 4, p_stake => ' Loser buys dinner ',
                               p_stake_kind => 'forfeit', p_timezone => 'Europe/Madrid', p_starts_on => null);
  assert c.stake = 'Loser buys dinner' and c.winner_stake is null and c.loser_stake is null, c.stake;

  -- One part, blanks ignored
  c := public.create_challenge('One', 4, 4, 'ignored', 'forfeit', 'Europe/Madrid', null, '  ', ' Buys the coffees ');
  assert c.stake = 'Last place: Buys the coffees' and c.winner_stake is null and c.loser_stake = 'Buys the coffees', c.stake;
  c := public.create_challenge('One', 4, 4, 'ignored', 'reward', 'Europe/Madrid', null, 'Picks the plan');
  assert c.stake = 'Winner: Picks the plan', c.stake;

  -- Both, at their longest
  c := public.create_challenge('Both', 4, 4, 'ignored', 'forfeit', 'Europe/Madrid', null, repeat('w', 120), repeat('l', 120));
  assert char_length(c.stake) = 263, char_length(c.stake)::text;
  begin
    perform public.create_challenge('Long', 4, 4, 's', 'forfeit', 'Europe/Madrid', null, null, repeat('l', 121));
    raise exception 'SHOULD_HAVE_FAILED: long';
  exception when check_violation then null; end;
  begin
    perform public.create_challenge('Nothing', 4, 4, ' ', 'forfeit', 'Europe/Madrid', null, ' ', null);
    raise exception 'SHOULD_HAVE_FAILED: no stake';
  exception when check_violation then null; end;

  -- The invite shows the sentence, and the rematch takes its own parts
  c := public.create_challenge('Crew', 4, 4, '-', 'forfeit', 'Europe/Madrid', null, 'Picks the plan', 'Buys everyone dinner');
  perform set_config('request.jwt.claims', json_build_object('sub', beto, 'role', 'authenticated')::text, true);
  assert (select stake from public.preview_invite(c.code)) = 'Winner: Picks the plan · Last place: Buys everyone dinner', 'invite';
  perform public.join_challenge(c.code);
  perform set_config('role', 'postgres', true);
  update public.challenges set starts_on = (now() at time zone 'Europe/Madrid')::date - 28 where id = c.id;
  perform set_config('role', 'authenticated', true);
  new_id := public.create_rematch(p_challenge_id => c.id, p_stake => '-', p_stake_kind => 'forfeit', p_loser_stake => 'Does a dare');
  select * into r from public.challenges where id = new_id;
  assert r.stake = 'Last place: Does a dare' and r.winner_stake is null and r.loser_stake = 'Does a dare', r.stake;
  assert r.starts_on = (now() at time zone 'Europe/Madrid')::date, 'the rematch starts today';

  -- Nobody without an account
  assert not has_function_privilege('anon', 'public.create_challenge(text,int,int,text,text,text,date,text,text)', 'execute')
     and not has_function_privilege('anon', 'public.create_rematch(uuid,text,text,date,text,text)', 'execute'), 'anon';

  raise exception 'ALL_PASSED';
end;
$$;
