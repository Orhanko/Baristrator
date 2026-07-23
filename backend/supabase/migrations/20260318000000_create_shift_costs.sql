-- Create shift cost entries table.
-- Used to automatically compute shifts.cost as the sum of all cost entries.

create extension if not exists pgcrypto;

create table if not exists public.shift_costs (
  id uuid primary key default gen_random_uuid(),
  shift_id uuid not null references public.shifts(id) on delete cascade,
  venue_id uuid not null,
  type text not null check (type in ('withdrawal', 'consumption')),
  amount double precision not null check (amount > 0),
  description text,
  created_at timestamptz not null default now()
);

create index if not exists shift_costs_shift_id_idx on public.shift_costs (shift_id);
create index if not exists shift_costs_venue_id_idx on public.shift_costs (venue_id);

-- (Optional but useful) Enable realtime for the table if you use Supabase Realtime.
-- Safe to run even if already set.
alter publication supabase_realtime add table public.shift_costs;

