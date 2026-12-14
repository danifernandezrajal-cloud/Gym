-- Once a check-in exists, its photo can't come back different after being deleted.
drop policy "Add your own check-in photo" on storage.objects;
create policy "Add your own check-in photo"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'check-ins'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and not exists (
      select 1 from public.check_ins c
      where c.user_id = (select auth.uid()) and c.id::text = split_part(storage.filename(name), '.', 1)
    )
  );
