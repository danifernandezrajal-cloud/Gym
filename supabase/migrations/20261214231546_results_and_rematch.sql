-- Phase 4: results, worked out by the server once a round is over, and the rematch.

alter table public.challenges add column rematch_of uuid references public.challenges (id) on delete set null;
create index challenges_rematch_of_idx on public.challenges (rematch_of);

-- Null until the round is finished. Most visits wins and fewest pays, counting at most the
-- weekly target each week. Ties share the place; if everyone ties, nobody wins or pays.
-- People who deleted their account stay in the table but can't win or pay.
create function public.challenge_results(c public.challenges)
returns jsonb language sql stable set search_path = '' as $$
  with totals as (
    select m.id, m.user_id, coalesce(sum(w.visits), 0)::int as visits
    from public.challenge_members m
    left join lateral (
      select least(count(*), c.weekly_target) as visits
      from public.challenge_visits v where v.member_id = m.id group by v.week
    ) w on true
    where m.challenge_id = c.id
    group by m.id, m.user_id
  ), edges as (
    select max(visits) as most, min(visits) as fewest from totals where user_id is not null
  )
  select jsonb_agg(jsonb_build_object(
    'member_id', t.id, 'visits', t.visits,
    'won', t.user_id is not null and e.most > e.fewest and t.visits = e.most,
    'pays', t.user_id is not null and e.most > e.fewest and t.visits = e.fewest
  ) order by t.visits desc, t.id)
  from totals t cross join edges e
  where public.challenge_status(c) = 'finished';
$$;

-- The code of the rematch friends can still join, for people who played the original.
create function public.rematch_code(c public.challenges)
returns text language sql stable security definer set search_path = '' as $$
  select r.code from public.challenges r
  where r.rematch_of = c.id and private.is_member(c.id) and public.challenge_status(r) = 'upcoming'
  order by r.created_at desc limit 1;
$$;

-- Same rules and timezone with a new stake, from next Monday. Everyone else joins with its code.
create function public.create_rematch(p_challenge_id uuid, p_stake text, p_stake_kind text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  v_old public.challenges;
  v_new public.challenges;
begin
  perform private.require_user();
  -- The lock stops two people from creating two rematches at once.
  select * into v_old from public.challenges where id = p_challenge_id for update;
  if not found or not private.is_member(p_challenge_id) then
    raise exception 'challenge_not_found';
  end if;
  if public.challenge_status(v_old) <> 'finished' then
    raise exception 'challenge_not_finished';
  end if;
  if exists (select 1 from public.challenges r
             where r.rematch_of = v_old.id and public.challenge_status(r) in ('upcoming', 'active')) then
    raise exception 'rematch_exists';
  end if;
  v_new := public.create_challenge(v_old.name, v_old.weekly_target, v_old.duration_weeks, p_stake, p_stake_kind, v_old.timezone);
  update public.challenges set rematch_of = v_old.id where id = v_new.id;
  return v_new.id;
end;
$$;

revoke execute on function public.challenge_results(public.challenges), public.rematch_code(public.challenges),
  public.create_rematch(uuid, text, text) from public, anon, authenticated;
grant execute on function public.challenge_results(public.challenges), public.rematch_code(public.challenges),
  public.create_rematch(uuid, text, text) to authenticated;
