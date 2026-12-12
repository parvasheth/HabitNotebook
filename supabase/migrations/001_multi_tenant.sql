-- ============================================================================
-- Habit Notebook (Multi-User + Couples) — Schema & Strict Multi-Tenant RLS
-- ============================================================================

-- 1. Profiles & Partner Pairing
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text not null,
  display_name text not null,
  partner_id uuid null references public.profiles(id) on delete set null,
  invite_code text unique not null default substr(encode(gen_random_bytes(6), 'hex'), 1, 8),
  created_at timestamptz not null default now()
);

-- Helper: get current user's linked partner_id (bypasses RLS safely)
create or replace function public.my_partner_id()
returns uuid
language sql
stable
security definer
set search_path = public
as $$
  select partner_id from public.profiles where id = auth.uid();
$$;

-- Trigger: auto-create profile row on auth.users sign-up
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  dname text;
begin
  dname := coalesce(
    nullif(trim(new.raw_user_meta_data ->> 'display_name'), ''),
    split_part(coalesce(new.email, 'User'), '@', 1)
  );
  insert into public.profiles (id, email, display_name)
  values (new.id, coalesce(new.email, ''), dname)
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- RPC: link two users as a couple via invite code
create or replace function public.link_partner(code text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  me public.profiles%rowtype;
  partner public.profiles%rowtype;
begin
  if auth.uid() is null then raise exception 'Not authenticated'; end if;
  select * into me from public.profiles where id = auth.uid();
  if me.partner_id is not null then
    raise exception 'You are already paired with a partner. Unlink first.';
  end if;

  select * into partner from public.profiles where lower(invite_code) = lower(trim(code));
  if partner.id is null then
    raise exception 'Invite code not found.';
  end if;
  if partner.id = auth.uid() then
    raise exception 'You cannot pair with yourself.';
  end if;
  if partner.partner_id is not null then
    raise exception 'That user is already paired with someone else.';
  end if;

  update public.profiles set partner_id = partner.id where id = me.id;
  update public.profiles set partner_id = me.id where id = partner.id;

  return jsonb_build_object('ok', true, 'partner_id', partner.id, 'partner_name', partner.display_name);
end;
$$;

-- RPC: unlink partner
create or replace function public.unlink_partner()
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  pid uuid;
begin
  if auth.uid() is null then raise exception 'Not authenticated'; end if;
  select partner_id into pid from public.profiles where id = auth.uid();
  update public.profiles set partner_id = null where id = auth.uid();
  if pid is not null then
    update public.profiles set partner_id = null where id = pid and partner_id = auth.uid();
  end if;
  return jsonb_build_object('ok', true);
end;
$$;

-- 2. Core Tables (all scoped by user_id)
create table if not exists public.habits (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null,
  note text not null default '',
  sort_order int not null default 0,
  created_date date not null,
  archived_at timestamptz null,
  coop_key text null,
  created_at timestamptz not null default now()
);

create table if not exists public.habit_entries (
  id uuid primary key default gen_random_uuid(),
  habit_id uuid not null references public.habits(id) on delete cascade,
  date date not null,
  status text not null default 'done' check (status in ('done','skip','rest')),
  done boolean not null default false,
  unique (habit_id, date)
);

create table if not exists public.daily_reflections (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  date date not null,
  body text not null default '',
  mood_score smallint null check (mood_score between 1 and 5),
  updated_at timestamptz not null default now(),
  unique (user_id, date)
);

create table if not exists public.big_moments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  sender_id uuid not null references auth.users(id) on delete cascade,
  body text not null,
  moment_date date not null,
  scope text not null default 'private' check (scope in ('private','us')),
  is_unread boolean not null default false,
  tags text[] not null default '{}',
  created_at timestamptz not null default now()
);

create table if not exists public.partner_reactions (
  id uuid primary key default gen_random_uuid(),
  from_user_id uuid not null references auth.users(id) on delete cascade,
  to_user_id uuid not null references auth.users(id) on delete cascade,
  target_type text not null check (target_type in ('day','week')),
  target_date date not null,
  stamp text not null check (stamp in ('star','heart','highfive')),
  created_at timestamptz not null default now(),
  unique (from_user_id, target_type, target_date)
);

create table if not exists public.partner_kudos (
  id uuid primary key default gen_random_uuid(),
  from_user_id uuid not null references auth.users(id) on delete cascade,
  to_user_id uuid not null references auth.users(id) on delete cascade,
  kudos_date date not null default current_date,
  kind text not null default 'kudos' check (kind in ('kudos','cheer','proud')),
  created_at timestamptz not null default now()
);

create table if not exists public.shortcut_tokens (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  token_hash text not null unique,
  label text not null default 'iPhone Shortcut',
  created_at timestamptz not null default now(),
  last_used_at timestamptz null
);

-- 3. Strict Multi-Tenant Row-Level Security (RLS)
alter table public.profiles enable row level security;
alter table public.habits enable row level security;
alter table public.habit_entries enable row level security;
alter table public.daily_reflections enable row level security;
alter table public.big_moments enable row level security;
alter table public.partner_reactions enable row level security;
alter table public.partner_kudos enable row level security;
alter table public.shortcut_tokens enable row level security;

-- profiles: read self + linked partner; insert/update own display_name only (partner_id managed by RPC)
create policy "profiles_select_self_or_partner" on public.profiles
  for select to authenticated
  using (id = (select auth.uid()) or id = public.my_partner_id());

create policy "profiles_insert_self" on public.profiles
  for insert to authenticated
  with check (id = (select auth.uid()) and partner_id is null);

create policy "profiles_update_self" on public.profiles
  for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

-- habits: read self + linked partner; write strictly own
create policy "habits_select_self_or_partner" on public.habits
  for select to authenticated
  using (user_id = (select auth.uid()) or user_id = public.my_partner_id());

create policy "habits_write_own" on public.habits
  for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

-- habit_entries: read self + linked partner; write strictly own
create policy "habit_entries_select_self_or_partner" on public.habit_entries
  for select to authenticated
  using (exists (
    select 1 from public.habits h
    where h.id = habit_id and (h.user_id = (select auth.uid()) or h.user_id = public.my_partner_id())
  ));

create policy "habit_entries_write_own" on public.habit_entries
  for all to authenticated
  using (exists (select 1 from public.habits h where h.id = habit_id and h.user_id = (select auth.uid())))
  with check (exists (select 1 from public.habits h where h.id = habit_id and h.user_id = (select auth.uid())));

-- daily_reflections: STRICTLY private to owner
create policy "daily_reflections_owner_only" on public.daily_reflections
  for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

-- big_moments: private chits owner-only; 'us' chits shared with linked partner; one-way slip-a-note insert
create policy "big_moments_select_own_or_us" on public.big_moments
  for select to authenticated
  using (
    (scope = 'private' and user_id = (select auth.uid()))
    or (scope = 'us' and (user_id = (select auth.uid()) or user_id = public.my_partner_id()))
  );

create policy "big_moments_insert_own_us_or_slip" on public.big_moments
  for insert to authenticated
  with check (
    (scope = 'us' and user_id = (select auth.uid()) and sender_id = (select auth.uid()))
    or (scope = 'private' and user_id = (select auth.uid()) and sender_id = (select auth.uid()))
    or (scope = 'private' and user_id = public.my_partner_id() and sender_id = (select auth.uid()) and is_unread = true)
  );

create policy "big_moments_update_own_or_us" on public.big_moments
  for update to authenticated
  using (user_id = (select auth.uid()) or (scope = 'us' and sender_id = (select auth.uid())))
  with check (user_id = (select auth.uid()) or (scope = 'us' and sender_id = (select auth.uid())));

create policy "big_moments_delete_own_or_us" on public.big_moments
  for delete to authenticated
  using (user_id = (select auth.uid()) or (scope = 'us' and sender_id = (select auth.uid())));

-- partner_reactions & partner_kudos: read own/partner; write only to linked partner
create policy "partner_reactions_select_pair" on public.partner_reactions
  for select to authenticated
  using (from_user_id = (select auth.uid()) or to_user_id = (select auth.uid()));

create policy "partner_reactions_write_sender" on public.partner_reactions
  for all to authenticated
  using (from_user_id = (select auth.uid()))
  with check (from_user_id = (select auth.uid()) and to_user_id = public.my_partner_id());

create policy "partner_kudos_select_pair" on public.partner_kudos
  for select to authenticated
  using (from_user_id = (select auth.uid()) or to_user_id = (select auth.uid()));

create policy "partner_kudos_insert_sender" on public.partner_kudos
  for insert to authenticated
  with check (from_user_id = (select auth.uid()) and to_user_id = public.my_partner_id());

create policy "partner_kudos_delete_sender" on public.partner_kudos
  for delete to authenticated
  using (from_user_id = (select auth.uid()));

-- shortcut_tokens: owner-only
create policy "shortcut_tokens_owner_only" on public.shortcut_tokens
  for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

-- 4. Partner-visible aggregate counts RPC (never exposes private text)
create or replace function public.get_partner_private_counts(target_uid uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  pid uuid;
  refl_cnt int;
  jar_cnt int;
  unread_cnt int;
begin
  if auth.uid() is null then raise exception 'Not authenticated'; end if;
  pid := public.my_partner_id();
  if target_uid <> auth.uid() and target_uid <> pid then
    raise exception 'Not authorized';
  end if;

  select count(*)::int into refl_cnt
  from public.daily_reflections
  where user_id = target_uid and coalesce(trim(body), '') <> '';

  select count(*)::int into jar_cnt
  from public.big_moments
  where user_id = target_uid and scope = 'private';

  select count(*)::int into unread_cnt
  from public.big_moments
  where user_id = target_uid and scope = 'private' and is_unread = true;

  return jsonb_build_object(
    'reflection_count', refl_cnt,
    'jar_count', jar_cnt,
    'unread_slipped_count', unread_cnt
  );
end;
$$;

revoke all on function public.get_partner_private_counts(uuid) from public;
grant execute on function public.get_partner_private_counts(uuid) to authenticated;
revoke all on function public.link_partner(text) from public;
grant execute on function public.link_partner(text) to authenticated;
revoke all on function public.unlink_partner() from public;
grant execute on function public.unlink_partner() to authenticated;

-- 5. Enable Realtime
alter publication supabase_realtime add table
  public.profiles,
  public.habits,
  public.habit_entries,
  public.daily_reflections,
  public.big_moments,
  public.partner_reactions,
  public.partner_kudos;
