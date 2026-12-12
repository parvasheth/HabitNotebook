# Habit Notebook

**A calm, notebook-styled habit tracker, private journal, and big-moments jar—built for individuals and couples.**

- **Try it live:** https://habit-notebook-app.netlify.app

---

## What is Habit Notebook?

Most habit trackers feel like spreadsheets or guilt-inducing streak counters. **Habit Notebook** is designed to feel like a warm, paper dot-grid notebook on your phone or desktop—simple enough to use in 30 seconds a day, yet smart enough to show you *why* certain habits stick and others slip.

You can use it **solo** as your personal daily notebook, or **pair with a partner** (spouse, friend, or accountability buddy) to cheer each other on without ever giving up privacy over your personal reflections.

---

## How It Is Useful

- **Build consistency without guilt:** Track habits with **Done (`✓`)**, **Skipped (`✗`)**, or **Rest/Exempt (`—`)** so rest days or travel don't break your streaks or skew your percentages.
- **Catch missed days the next morning:** A gentle **Morning Grace Cue** highlights yesterday's unmarked habits before noon (and offers a `"Finish Sunday?"` prompt on Mondays) so late-night routines still get logged.
- **Spot real patterns:** Instead of just counting streaks, the **Pattern Recogniser** tells you which weekday you tend to slip on, which habit acts as your **Keystone Habit** (lifting your other habits), and which habits boost your daily mood.
- **Keep a private space alongside shared motivation:** Even when paired as a couple, your **Daily Reflections**, **Mood scores**, and **Private Big Moments Jar** remain strictly yours—your partner only sees your habit progress, counts, and shared moments.
- **Make habit tracking fun:** Soft tactile sound effects, jar-shaking animations, pencil-stamp reactions, and instant **Kudos** turn daily check-ins into something you actually look forward to.
- **Feels like an iPhone app:** Add it to your iOS or Android Home Screen for a full-screen standalone experience with offline support.

---

## Features

### Habit Tracking & Analytics
- **3-State Weekly Grid (`✓` / `✗` / `—`):** Cycle through Done, Skipped, Rest/Exempt, or unmarked. Navigate past weeks anytime.
- **Quick Add & Archive:** Add new habits right from the top of the page, reorder them, edit criteria, or **Archive** old habits without losing historical stats.
- **Pattern Recogniser:**
  - Weekday **Pattern to Break** & **Pattern to Protect** with tailored tips.
  - **Keystone Habit Detection** (surfaces the habit that most boosts your other habits).
  - **Private Mood Correlation** (links habits to higher daily mood/energy scores).
- **28-Day Stats & Heatmaps:** Switch between **28 Days**, **Quarter (90d)**, and **Year** heatmaps with per-habit filtering.

### Private Journaling & Big Moments Jar
- **Daily Reflection + Mood Dots:** Rate your daily mood/energy (`1–5`), write a reflection (auto-ticks your reflect/journal habit), and use the **`🎲 Prompt`** button for 16 calm journaling prompts.
- **Search & Resurfacing:** Filter reflections by keyword or month, and rediscover memories with **"On This Day"** (1 month, 6 months, and 1 year ago).
- **Big Moments Jar (`My Jar` | `Us Jar`):** Save good days as tagged chits (`Career`, `Travel`, `Us`, `Small Win`, or custom tags), filter by tag, and shake the jar to draw a random chit on tough days.
- **One-Tap Export & Keepsake Print:** Download a **Markdown (`.md`)** backup, **Habit Log (`.csv`)**, or print a clean **Keepsake PDF** of your jar chits.

### Couples & Accountability Mode
- **Easy Invite-Code Pairing:** Share an 8-character code under **Pair Partner** to link two accounts (and unlink anytime).
- **Kudos / Upvotes:** Send instant encouragement (**👏 Give Kudos**, **🔥 Cheer**, **💛 Proud**) from your partner's tab.
- **Pencil-Stamp Reactions:** Leave hand-drawn stamps (`★`, `♡`, `🙌`) on your partner's completed days and high-score weeks.
- **Slip a Note & Shared `Us Jar`:** Drop a surprise note into your partner's jar (their jar glows gold until they draw it) and collect shared milestones in the **Us Jar**.
- **Co-op Habits:** Link matching habits between partners to highlight days you both complete (`♥`) and track a **Joint Streak**.

---

## Technical Architecture & Privacy

- **Stack:** Single-file Vanilla HTML/CSS/JS PWA (`index.html`), `manifest.webmanifest`, `apple-touch-icon.png`, Supabase (Auth, Postgres, RLS, Realtime, Edge Functions), and Netlify static hosting. Zero build step and zero external audio files (Web Audio API synthesizer).
- **Full Zero-Knowledge End-to-End Encryption (E2EE):**
  - **Personal data (`daily_reflections` text/mood, private `big_moments`, solo `habits`):** Encrypted client-side in the browser using **PBKDF2-SHA256** (150,000 iterations) + **AES-GCM-256** (`enc:v1:...`) before leaving the device.
  - **Couple-shared data (paired `habits`, `Us Jar`, `Slip a note`):** Encrypted client-side using a derived **ECDH P-256** shared **AES-GCM-256** couple key (`enc:c1:...`).
  - Even the Supabase project admin sees only unreadable ciphertext across all user-authored text tables.
- **Strict Postgres Row-Level Security (RLS):**
  - Private reflections and private jar chits are restricted to `user_id = auth.uid()`.
  - Partner-visible reflection and jar counts are served only via a `SECURITY DEFINER` RPC (`get_partner_private_counts()`).
- **Offline Support:** `localStorage` cache for instant launch + offline mutation queue that auto-flushes on reconnect (`Saved` / `Syncing…` / `Offline — N queued`).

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
