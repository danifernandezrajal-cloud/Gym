-- Deletes the signed-in person's account. Their profile goes with it; the trigger on
-- profiles frees upcoming seats and leaves an anonymous row in rounds already running.
create function public.delete_account()
returns void language plpgsql security definer set search_path = '' as $$
begin
  delete from auth.users where id = private.require_user();
end;
$$;
revoke execute on function public.delete_account() from public, anon;
grant execute on function public.delete_account() to authenticated;
