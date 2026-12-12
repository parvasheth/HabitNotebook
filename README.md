# Habit Notebook

A calm, notebook-styled **solo & couples habit tracker, private journal, and big-moments jar** with **Full Zero-Knowledge End-to-End Encryption (E2EE)**, offline sync, and iPhone PWA support.

- **Live App:** https://habit-notebook-app.netlify.app
- **Stack:** Single-file Vanilla HTML/CSS/JS PWA + Supabase (Auth, Postgres, RLS, Realtime, Edge Functions) + Netlify static hosting.

---

## Why Habit Notebook?

- **Solo or Couples Mode:** Sign up and start tracking solo right away, or tap **Pair Partner** to share an 8-character invite code and unlock two-person motivation features.
- **Full Zero-Knowledge E2EE:** All user-authored text—habits, reflections, mood scores, and jar chits—is encrypted **client-side** in the browser (`PBKDF2-SHA256` 150,000 iterations + `AES-GCM-256`, plus `ECDH P-256` shared keys for paired couples) before reaching Supabase. Even the database admin only sees `enc:v1:...` / `enc:c1:...` ciphertext.
- **Zero Build Step:** One `index.html`, a manifest, and a 180×180 icon. No frameworks, no bundlers, no external audio files.

---

## Features

- **3-State Habit Grid (`✓` / `✗` / `—`)**
  - Tap squares to cycle unmarked → `✓` (Done) → `✗` (Skipped) → `—` (Rest/Exempt) → unmarked.
  - `—` days are excluded from all percentages/scores and preserve active streaks.
  - **Archive vs. Delete:** Archive habits to hide them from current/future weeks while keeping historical data intact.
- **Morning Grace Cue**
  - Before 12:00 PM local time, softly highlights yesterday's unmarked cells and shows a dismissible `"Finish Sunday?"` strip on Monday mornings.
- **Optimistic UI & Offline Write Queue**
  - Instant `localStorage` cache hydration on launch; offline edits queue locally and auto-flush on reconnect (`Saved` / `Syncing…` / `Offline — N queued`).
- **Smart Pattern Recogniser & Heatmaps**
  - Weekday **Pattern to Break / Protect** with actionable tips.
  - **Keystone Habit Detection** (once 14+ days of logs exist) and private **Mood Correlation** (once 10+ mood entries exist).
  - Switchable **28 Days | Quarter (90d) | Year** notebook-ink heatmaps with per-habit filtering.
- **Private Journaling & Mood**
  - 1–5 Mood/Energy dot selector, `🎲` Prompt Dice (16 calm prompts), keyword search & month filter, and **"On This Day"** resurfacing (1m / 6m / 1y ago).
- **Big Moments Jar (`My Jar` | `Us Jar`)**
  - Quick-select & custom tags with tag filtering and jar-shake animation.
  - **Couples:** **Slip a Note** into your partner's jar (golden unread glow, drawn first) and a shared **Us Jar** for couple milestones.
- **Couples Motivation**
  - **Partner Kudos / Upvotes** (`👏 Give Kudos`, `🔥 Cheer`, `💛 Proud`) with live counts.
  - **Pencil-Stamp Reactions** (`★`, `♡`, `🙌`) on completed days/weeks.
  - **Co-op Habits** linking matching habits between partners (`♥` highlight + Joint Streak).
- **Interactive Web Audio SoundFX**
  - Synthesized tactile sounds for taps, yes, no, rest, stamps, jar chits, and all-done fanfare (with `🔊 Sound on` / `🔇 Muted` toggle).
- **One-Tap Export & Keepsake Print**
  - Export **Markdown (`.md`)**, **CSV (`.csv`)**, or **Print / Save Keepsake PDF**.
- **iOS Shortcuts Integration**
  - Generate hashed personal API tokens in the **Shortcuts** modal to tick habits via `POST /functions/v1/shortcut-tick`.

---

## Self-Hosting / Setup

1. **Create a Supabase Project** (free tier) and run the SQL migrations in order in the SQL Editor:
   - `supabase/migrations/001_multi_tenant.sql`
   - `supabase/migrations/002_private_e2ee.sql`
   - `supabase/migrations/003_full_e2ee.sql`
2. **Configure Auth:**
   - Under **Authentication → URL Configuration**, set **Site URL** to your deployed URL and add `https://your-site/**` to Redirect URLs.
   - Under **Authentication → Providers → Email**, toggle **Confirm email** OFF if you want instant password sign-up without email rate limits.
3. **Update `HABIT_TRACKER_CONFIG`** in `index.html` with your Supabase URL and public `anon` key.
4. **Deploy the Edge Function** (optional, for iOS Shortcuts):
   ```bash
   supabase functions deploy shortcut-tick --no-verify-jwt
   ```
   *(Since habit names are E2EE-encrypted, pass `"habit": "<habit_uuid>"` in the Shortcut JSON body.)*
5. **Host Static Files** (`index.html`, `apple-touch-icon.png`, `manifest.webmanifest`) on Netlify, GitHub Pages, or Vercel.
