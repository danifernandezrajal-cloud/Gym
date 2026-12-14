-- Ends in an error so nothing is kept: "ALL_PASSED" is success.
do $$
declare ana uuid := gen_random_uuid(); beto uuid := gen_random_uuid();
begin
  insert into auth.users (id, email) values (ana, 'ana@example.test'), (beto, 'beto@example.test');
  perform set_config('request.jwt.claims', json_build_object('sub', ana, 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);
  perform public.delete_account();
  perform set_config('role', 'postgres', true);
  assert not exists (select 1 from auth.users where id = ana), 'own account deleted';
  assert not exists (select 1 from public.profiles where id = ana), 'own profile deleted';
  assert exists (select 1 from auth.users where id = beto), 'other accounts untouched';
  perform set_config('request.jwt.claims', '{"role":"anon"}', true);
  perform set_config('role', 'anon', true);
  begin
    perform public.delete_account();
    raise exception 'SHOULD_HAVE_FAILED: signed out';
  exception when insufficient_privilege then null;
  end;
  raise exception 'ALL_PASSED';
end;
$$;
