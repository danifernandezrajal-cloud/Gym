-- A photo for each challenge. Only its creator sets, changes or removes it; its crew sees it.

alter table public.challenges add column photo_path text
  check (photo_path like id::text || '/%' and char_length(photo_path) <= 200);

-- Answer only about the signed-in person. They take text because storage folders are text.
create function private.is_member_of(p_challenge_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.challenge_members m
    where m.challenge_id::text = p_challenge_id and m.user_id = (select auth.uid())
  );
$$;

create function private.created_challenge(p_challenge_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.challenges c
    where c.id::text = p_challenge_id and c.creator_id = (select auth.uid()) and c.cancelled_at is null
  );
$$;

-- Storage: `challenge-photos/<challenge id>/<any name>.jpg`. A new name each time, never replaced.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('challenge-photos', 'challenge-photos', false, 2097152, array['image/jpeg']);

create policy "Crews see their challenge's photo"
  on storage.objects for select to authenticated
  using (bucket_id = 'challenge-photos' and private.is_member_of((storage.foldername(name))[1]));

create policy "The creator adds the challenge's photo"
  on storage.objects for insert to authenticated
  with check (bucket_id = 'challenge-photos' and private.created_challenge((storage.foldername(name))[1]));

create policy "The creator deletes the challenge's photo"
  on storage.objects for delete to authenticated
  using (bucket_id = 'challenge-photos' and private.created_challenge((storage.foldername(name))[1]));

-- Points the challenge at an uploaded photo, or at none with null.
create function public.set_challenge_photo(p_challenge_id uuid, p_path text default null)
returns void language plpgsql security definer set search_path = '' as $$
declare
  v_user uuid := (select auth.uid());
  v_challenge public.challenges;
begin
  if v_user is null then
    raise exception 'not_signed_in';
  end if;
  select * into v_challenge from public.challenges where id = p_challenge_id;
  if v_challenge.id is null or not private.is_member(p_challenge_id) then
    raise exception 'challenge_not_found';
  end if;
  if v_challenge.cancelled_at is not null then
    raise exception 'challenge_cancelled';
  end if;
  if v_challenge.creator_id is distinct from v_user then
    raise exception 'not_the_creator';
  end if;
  if p_path is not null and not exists (
    select 1 from storage.objects
    where bucket_id = 'challenge-photos' and name = p_path
      and (storage.foldername(name))[1] = p_challenge_id::text
  ) then
    raise exception 'photo_missing';
  end if;
  update public.challenges set photo_path = p_path where id = p_challenge_id;
end;
$$;

-- Postgres lets everyone run new functions; keep only what signed-in people need.
revoke execute on function private.is_member_of(text), private.created_challenge(text),
  public.set_challenge_photo(uuid, text) from public, anon, authenticated;
grant execute on function private.is_member_of(text), private.created_challenge(text),
  public.set_challenge_photo(uuid, text) to authenticated;
