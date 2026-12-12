-- ============================================================================
-- Habit Notebook — Full Zero-Knowledge E2EE (Habits + Couple ECDH Keys)
-- ============================================================================

alter table public.profiles
  add column if not exists ecdh_public_jwk jsonb null,
  add column if not exists ecdh_private_enc text null;
