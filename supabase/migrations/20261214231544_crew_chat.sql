-- Phase 3: chat and reactions, private to each challenge's crew.

create table public.challenge_messages (
  -- Chosen by the app, so a retry can't post twice.
  id uuid primary key,
  challenge_id uuid not null references public.challenges (id) on delete cascade,
  user_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  body text not null check (char_length(btrim(body)) between 1 and 2000),
  created_at timestamptz not null default now()
);
create index challenge_messages_challenge_id_idx on public.challenge_messages (challenge_id, created_at desc);
create index challenge_messages_user_id_idx on public.challenge_messages (user_id);

-- A check-in can be in several chats; reactions stay in the one they were made in.
create table public.check_in_reactions (
  challenge_id uuid not null references public.challenges (id) on delete cascade,
  check_in_id uuid not null references public.check_ins (id) on delete cascade,
  user_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  emoji text not null check (emoji in ('💪', '🔥', '👏', '😂', '🤨')),
  primary key (challenge_id, check_in_id, user_id, emoji)
);
create index check_in_reactions_check_in_id_idx on public.check_in_reactions (check_in_id);
create index check_in_reactions_user_id_idx on public.check_in_reactions (user_id);

alter table public.challenge_messages enable row level security;
alter table public.check_in_reactions enable row level security;

create policy "Members read their chat"
  on public.challenge_messages for select to authenticated
  using (private.is_member(challenge_id));
create policy "Members write in their chat"
  on public.challenge_messages for insert to authenticated
  with check (user_id = (select auth.uid()) and private.is_member(challenge_id));
create policy "Delete your own messages"
  on public.challenge_messages for delete to authenticated
  using (user_id = (select auth.uid()));

create policy "Members read reactions in their chat"
  on public.check_in_reactions for select to authenticated
  using (private.is_member(challenge_id));
create policy "Members react to check-ins that count in their challenge"
  on public.check_in_reactions for insert to authenticated
  with check (
    user_id = (select auth.uid()) and private.is_member(challenge_id)
    and exists (
      select 1 from public.challenge_visits v
      where v.challenge_id = check_in_reactions.challenge_id and v.check_in_id = check_in_reactions.check_in_id
    )
  );
create policy "Take back your own reactions"
  on public.check_in_reactions for delete to authenticated
  using (user_id = (select auth.uid()));

revoke all on public.challenge_messages, public.check_in_reactions from anon, authenticated;
grant select, delete on public.challenge_messages, public.check_in_reactions to authenticated;
-- Author and time always come from the server.
grant insert (id, challenge_id, body) on public.challenge_messages to authenticated;
grant insert (challenge_id, check_in_id, emoji) on public.check_in_reactions to authenticated;
