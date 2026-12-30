-- Run this once in Supabase Dashboard -> SQL Editor.
-- Stores per-player cloud saves securely behind the Vercel serverless API (/api/save & /api/leaderboard).

create table if not exists public.lumber_saves (
  player_id text primary key,
  secret_hash text not null,
  display_name text not null default 'Pemain',
  save_version int not null default 5,
  save_data jsonb not null,
  lifetime_earned bigint not null default 0,
  company_level int not null default 1,
  prestige_count int not null default 0,
  updated_at timestamptz not null default now()
);

create index if not exists idx_lumber_saves_leaderboard
  on public.lumber_saves (lifetime_earned desc, prestige_count desc, updated_at desc);

-- Keep direct public PostgREST access locked down since writes go through the server API via DATABASE_URL.
alter table public.lumber_saves enable row level security;

create or replace view public.lumber_leaderboard as
  select
    display_name,
    lifetime_earned,
    company_level,
    prestige_count,
    updated_at
  from public.lumber_saves
  order by lifetime_earned desc, prestige_count desc, updated_at desc
  limit 20;
