-- Ana creates a challenge, Beto joins, Carla is an outsider.
-- Ends in an error so nothing is kept: "ALL_PASSED" is success.
do $$
declare
  ana uuid := gen_random_uuid(); beto uuid := gen_random_uuid(); carla uuid := gen_random_uuid();
  c public.challenges; other public.challenges;
  path text; stmt text;
begin
  insert into auth.users (id, email) values
    (ana, 'ana@example.test'), (beto, 'beto@example.test'), (carla, 'carla@example.test');
  perform set_config('request.jwt.claims', json_build_object('sub', ana, 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);
  -- Deleting a row here is what the Storage API does; RLS still decides which rows.
  perform set_config('storage.allow_delete_query', 'true', true);
  c := public.create_challenge('One', 4, 8, 'Dinner', 'forfeit', 'Europe/Madrid');
  other := public.create_challenge('Two', 3, 4, 'Coffee', 'forfeit', 'Europe/Madrid');
  path := c.id || '/first.jpg';
  perform set_config('request.jwt.claims', json_build_object('sub', beto, 'role', 'authenticated')::text, true);
  perform public.join_challenge(c.code);

  -- Ana uploads and sets it; a path that wasn't uploaded, or in another challenge's folder, fails
  perform set_config('request.jwt.claims', json_build_object('sub', ana, 'role', 'authenticated')::text, true);
  begin
    perform public.set_challenge_photo(c.id, path);
    raise exception 'SHOULD_HAVE_FAILED: not uploaded';
  exception when others then assert sqlerrm = 'photo_missing', sqlerrm; end;
  insert into storage.objects (bucket_id, name) values ('challenge-photos', path);
  insert into storage.objects (bucket_id, name) values ('challenge-photos', other.id || '/x.jpg');
  begin
    perform public.set_challenge_photo(c.id, other.id || '/x.jpg');
    raise exception 'SHOULD_HAVE_FAILED: other folder';
  exception when others then assert sqlerrm = 'photo_missing', sqlerrm; end;
  perform public.set_challenge_photo(c.id, path);
  assert (select photo_path from public.challenges where id = c.id) = path, 'photo set';

  -- Beto sees it but can't add, delete or set one
  perform set_config('request.jwt.claims', json_build_object('sub', beto, 'role', 'authenticated')::text, true);
  assert (select photo_path from public.challenges where id = c.id) = path, 'crew reads the path';
  assert (select count(*) from storage.objects where bucket_id = 'challenge-photos' and name = path) = 1, 'crew sees the photo';
  begin
    insert into storage.objects (bucket_id, name) values ('challenge-photos', c.id || '/beto.jpg');
    raise exception 'SHOULD_HAVE_FAILED: member uploads';
  exception when insufficient_privilege then null; end;
  delete from storage.objects where bucket_id = 'challenge-photos' and name = path;
  perform set_config('role', 'postgres', true);
  assert (select count(*) from storage.objects where bucket_id = 'challenge-photos' and name = path) = 1, 'member deletes nothing';
  perform set_config('role', 'authenticated', true);
  begin
    perform public.set_challenge_photo(c.id, null);
    raise exception 'SHOULD_HAVE_FAILED: member sets';
  exception when others then assert sqlerrm = 'not_the_creator', sqlerrm; end;
  foreach stmt in array array[
    format('update public.challenges set photo_path = null where id = %L', c.id)
  ] loop
    begin
      execute stmt;
      raise exception 'SHOULD_HAVE_FAILED: %', stmt;
    exception when insufficient_privilege then null;
    end;
  end loop;

  -- Carla sees nothing and can't touch it
  perform set_config('request.jwt.claims', json_build_object('sub', carla, 'role', 'authenticated')::text, true);
  assert (select count(*) from storage.objects where bucket_id = 'challenge-photos') = 0, 'outsider sees no photo';
  begin
    perform public.set_challenge_photo(c.id, null);
    raise exception 'SHOULD_HAVE_FAILED: outsider sets';
  exception when others then assert sqlerrm = 'challenge_not_found', sqlerrm; end;
  begin
    insert into storage.objects (bucket_id, name) values ('challenge-photos', c.id || '/carla.jpg');
    raise exception 'SHOULD_HAVE_FAILED: outsider uploads';
  exception when insufficient_privilege then null; end;

  -- Ana removes it and deletes the file; after cancelling, nothing more
  perform set_config('request.jwt.claims', json_build_object('sub', ana, 'role', 'authenticated')::text, true);
  perform public.set_challenge_photo(c.id, null);
  assert (select photo_path from public.challenges where id = c.id) is null, 'photo removed';
  delete from storage.objects where bucket_id = 'challenge-photos' and name = path;
  perform set_config('role', 'postgres', true);
  assert (select count(*) from storage.objects where bucket_id = 'challenge-photos' and name = path) = 0, 'creator deletes';
  perform set_config('role', 'authenticated', true);
  perform public.cancel_challenge(other.id);
  begin
    perform public.set_challenge_photo(other.id, null);
    raise exception 'SHOULD_HAVE_FAILED: cancelled';
  exception when others then assert sqlerrm = 'challenge_cancelled', sqlerrm; end;

  raise exception 'ALL_PASSED';
end $$;
