-- Run once in the Supabase SQL Editor after the original leaderboard setup.
-- Gives each browser profile one stable row so changing its display name updates that row.
begin;

alter table public.leaderboard
  add column if not exists player_id text;

update public.leaderboard
set player_id = 'legacy-' || gen_random_uuid()::text
where player_id is null;

alter table public.leaderboard
  alter column player_id set not null;

alter table public.leaderboard
  drop constraint if exists leaderboard_pkey;

alter table public.leaderboard
  add constraint leaderboard_pkey primary key (player_id);

drop function if exists public.submit_leaderboard_score(text, integer);

create or replace function public.submit_leaderboard_score(
  p_player_id text,
  p_username text,
  p_score integer,
  p_previous_username text
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if nullif(trim(p_player_id), '') is null
     or nullif(trim(p_username), '') is null
     or p_score < 0 then
    raise exception 'Invalid leaderboard submission';
  end if;

  update public.leaderboard
  set username = left(trim(p_username), 15),
      score = greatest(score, p_score),
      updated_at = now()
  where player_id = p_player_id;

  if found then
    return;
  end if;

  -- Attach an existing name-based row to this browser profile on its first upgraded submission.
  if nullif(trim(p_previous_username), '') is not null then
    update public.leaderboard
    set player_id = p_player_id,
        username = left(trim(p_username), 15),
        score = greatest(score, p_score),
        updated_at = now()
    where username = left(trim(p_previous_username), 15);

    if found then
      return;
    end if;
  end if;

  -- Renames can sync without creating a zero-score row for a brand-new profile.
  if p_score = 0 then
    return;
  end if;

  insert into public.leaderboard (player_id, username, score)
  values (p_player_id, left(trim(p_username), 15), p_score)
  on conflict (player_id) do update
  set username = excluded.username,
      score = greatest(leaderboard.score, excluded.score),
      updated_at = now();
end;
$$;

grant execute on function public.submit_leaderboard_score(text, text, integer, text)
  to anon, authenticated;

commit;
