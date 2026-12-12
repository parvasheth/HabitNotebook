# Habit Notebook — Solo & Couples Habit Tracker

A generic, multi-user and couples notebook-styled habit tracker, private journal, and big-moments jar built as a static PWA backed by Supabase and hosted on Netlify.

- **Live App:** https://habit-notebook-app.netlify.app
- **Supabase Project:** `habit-notebook` (`bojmnwyrggbwrvougnmj`)

---

## Features

- **Public Sign-Up & Sign-In**
  - Any user can create an account with **Display Name + Email + Password** (or sign in with Magic Link / Password).
  - Starts with a clean blank slate—no hardcoded names or personal seed data.
- **Solo or Couples Mode**
  - **Solo:** Clean single-person notebook with no partner clutter.
  - **Paired Couple:** Tap **Pair Partner** in the top bar to share or enter an 8-character **Invite Code** (`link_partner()`). Automatically unlocks two-person tabs, **Partner Kudos / Upvotes** (`👏`, `🔥`, `💛`), **Pencil-Stamp Reactions** (`★`, `♡`, `🙌`), **Co-op Habits** (`♥` + Joint Streak), **Slip a Note**, and the shared **Us Jar**.
- **Full Zero-Knowledge E2EE & Strict Multi-Tenant Privacy**
  - **Personal data (`daily_reflections` text/mood, private `big_moments`, solo `habits`):** Encrypted client-side (`PBKDF2-SHA256` 150k iterations + `AES-GCM-256`, `enc:v1:...`) before leaving the browser.
  - **Couple-shared data (paired `habits`, `Us Jar`, `Slip a note`):** Encrypted client-side with a derived **ECDH P-256** shared `AES-GCM-256` couple key (`enc:c1:...`), so even the Supabase project admin sees only unreadable ciphertext across **all** user-authored text tables.
  - Linked partners see only aggregate reflection/jar counts via `get_partner_private_counts(target_uid)`.
- **All Notebook & PWA Features**
  - Optimistic UI, `localStorage` cache, and offline write queue (`Saved` / `Syncing…` / `Offline — N queued`).
  - Morning Grace Cue + Monday `"Finish Sunday?"` strip.
  - 3-state habit toggle (`✓` / `✗` / `—` Rest/Exempt), Archive/Restore/Delete.
  - Private 1–5 Mood/Energy dots, `🎲` Prompt Dice, reflection search & month filter, **"On This Day"** resurfacing.
  - Keystone Habit detection, private Mood Correlation, and `28 Days | Quarter (90d) | Year` heatmaps.
  - One-tap **Markdown (`.md`)**, **CSV (`.csv`)**, and **Keepsake Print PDF** export.
  - Zero-dependency Web Audio `SoundFX` + mute toggle.
  - iOS Shortcuts Edge Function (`supabase/functions/shortcut-tick/index.ts`) + token manager.

---

## Project Files

| File | Purpose |
| :--- | :--- |
| `index.html` | Single-file multi-tenant PWA. |
| `apple-touch-icon.png` | 180×180 Home Screen icon. |
| `manifest.webmanifest` | Standalone PWA manifest. |
| `supabase/migrations/001_multi_tenant.sql` | Multi-tenant schema (`profiles`, `habits`, `habit_entries`, `daily_reflections`, `big_moments`, `partner_reactions`, `partner_kudos`, `shortcut_tokens`), pairing RPCs, and strict RLS. |
| `supabase/migrations/002_private_e2ee.sql` | Adds `e2ee_salt` on `profiles` and `mood_enc` on `daily_reflections` for client-side zero-knowledge encryption. |
| `supabase/migrations/003_full_e2ee.sql` | Adds `ecdh_public_jwk` and `ecdh_private_enc` on `profiles` for full ECDH couple + habit encryption. |
| `supabase/functions/shortcut-tick/index.ts` | Edge Function for iOS Shortcuts habit logging. |
