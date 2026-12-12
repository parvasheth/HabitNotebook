-- ============================================================================
-- Habit Notebook — Private-Only Zero-Knowledge E2EE Support
-- ============================================================================

alter table public.profiles
  add column if not exists e2ee_salt text null;

alter table public.daily_reflections
  add column if not exists mood_enc text null;
