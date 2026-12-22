-- One reaction per person and photo in each chat: a new one takes the place of the last.
-- Here rather than in the app, so older versions follow it too. Several left from before stay
-- until that person reacts again.
create function private.replace_reaction()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  -- Two quick taps wait for each other, so both can't stay.
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(
    concat_ws(':', 'reaction', new.challenge_id, new.check_in_id, new.user_id), 0));
  -- Only ever the reactions of whoever is reacting: row security checks new.user_id, and if it
  -- says no, this is undone too.
  delete from public.check_in_reactions
  where challenge_id = new.challenge_id and check_in_id = new.check_in_id and user_id = new.user_id;
  return new;
end;
$$;
revoke all on function private.replace_reaction() from public, anon, authenticated;
create trigger replace_reaction before insert on public.check_in_reactions
  for each row execute function private.replace_reaction();

-- Changing your mind doesn't notify again: the key no longer has the emoji.
create or replace function private.queue_reaction()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into private.outbox (user_id, challenge_id, kind, actor_id, body, dedupe_key)
  select ci.user_id, new.challenge_id, 'chat', new.user_id,
         private.name_of(new.user_id) || ' reacted ' || new.emoji || ' to your photo',
         concat_ws(':', 'reaction', new.challenge_id, new.check_in_id, new.user_id)
  from public.check_ins ci where ci.id = new.check_in_id and ci.user_id <> new.user_id
  on conflict (dedupe_key) do nothing;
  return null;
end;
$$;
