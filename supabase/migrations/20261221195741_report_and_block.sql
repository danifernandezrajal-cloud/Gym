-- Reporting and blocking, as the App Store asks of apps where people share messages and photos.
-- A report is kept for review and hides that message or photo from whoever reported it.
-- Blocking someone hides their messages and photos and stops their notifications; their visits
-- still count, since the rules of a challenge never change.

create table public.blocks (
  blocker_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  blocked_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);
create index blocks_blocked_id_idx on public.blocks (blocked_id);

create table private.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid references public.profiles (id) on delete set null,
  kind text not null check (kind in ('message', 'photo', 'person')),
  -- The message, the check-in, or the person.
  target_id uuid not null,
  -- Who wrote, took or is the reported thing, and a copy of a message, for review.
  author_id uuid,
  body text,
  reason text not null check (reason in ('abusive', 'sexual', 'spam', 'other')),
  created_at timestamptz not null default now(),
  reviewed_at timestamptz
);
create index reports_reporter_id_idx on private.reports (reporter_id, target_id);

alter table public.blocks enable row level security;
alter table private.reports enable row level security;

create policy "Read who you blocked" on public.blocks for select to authenticated
  using (blocker_id = (select auth.uid()));
create policy "Block someone in your challenges" on public.blocks for insert to authenticated
  with check (blocker_id = (select auth.uid()) and private.shares_challenge_with(blocked_id::text));
create policy "Unblock" on public.blocks for delete to authenticated
  using (blocker_id = (select auth.uid()));

revoke all on public.blocks from anon, authenticated;
grant select, delete on public.blocks to authenticated;
grant insert (blocked_id) on public.blocks to authenticated;

-- Hidden from the person asking: written by someone they blocked, or reported by them.
create function private.is_hidden(p_author uuid, p_item uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.blocks b where b.blocker_id = (select auth.uid()) and b.blocked_id = p_author)
      or exists (select 1 from private.reports r where r.reporter_id = (select auth.uid()) and r.target_id = p_item);
$$;

drop policy "Members read their chat" on public.challenge_messages;
create policy "Members read their chat"
  on public.challenge_messages for select to authenticated
  using (private.is_member(challenge_id) and (user_id = (select auth.uid()) or not private.is_hidden(user_id, id)));

-- The visit stays in the standings; only the photo and caption are hidden.
create or replace function private.can_see_check_in(p_check_in_id text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1
    from public.challenge_visits v
    join public.challenge_members me using (challenge_id)
    where v.check_in_id::text = p_check_in_id and me.user_id = (select auth.uid())
  ) and not exists (
    select 1 from public.check_ins ci
    where ci.id::text = p_check_in_id and ci.user_id <> (select auth.uid()) and private.is_hidden(ci.user_id, ci.id)
  );
$$;

-- Nothing reaches someone from a person they blocked: chat, photos, reactions or nudges.
create function private.skip_blocked()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.actor_id is not null and exists (
    select 1 from public.blocks b where b.blocker_id = new.user_id and b.blocked_id = new.actor_id
  ) then
    return null;
  end if;
  return new;
end;
$$;
create trigger skip_blocked before insert on private.outbox
  for each row execute function private.skip_blocked();

create function public.report(p_kind text, p_target uuid, p_reason text)
returns void language plpgsql security definer set search_path = '' as $$
declare
  v_user uuid := private.require_user();
  v_author uuid;
  v_body text;
begin
  if p_reason is null or p_reason not in ('abusive', 'sexual', 'spam', 'other') then
    raise exception 'invalid_report';
  end if;
  case p_kind
    when 'message' then
      select m.user_id, m.body into v_author, v_body from public.challenge_messages m
      where m.id = p_target and private.is_member(m.challenge_id);
    when 'photo' then
      select ci.user_id into v_author from public.check_ins ci
      where ci.id = p_target and private.can_see_check_in(ci.id::text);
    when 'person' then
      if private.shares_challenge_with(p_target::text) then v_author := p_target; end if;
    else
      raise exception 'invalid_report';
  end case;
  if v_author is null or v_author = v_user then
    raise exception 'not_found';
  end if;
  insert into private.reports (reporter_id, kind, target_id, author_id, body, reason)
  values (v_user, p_kind, p_target, v_author, v_body, p_reason);
end;
$$;

revoke execute on function private.is_hidden(uuid, uuid), private.skip_blocked(), public.report(text, uuid, text)
  from public, anon, authenticated;
grant execute on function private.is_hidden(uuid, uuid), public.report(text, uuid, text) to authenticated;
