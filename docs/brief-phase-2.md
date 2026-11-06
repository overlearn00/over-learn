# Phase 2 — Apprentissage (avatar, exercices, progression, abonnement)

> Brief rédigé le 2026-11-06, à coller dans Claude Code (texte en anglais
> ci-dessous). À lire avec `CLAUDE.md`, `docs/brief-phase-1.md` et
> `docs/plan-tables-restantes.md`. Avancement : `TACHES.md`.
>
> **Principe de cette phase** : chaque décision produit arbitrée ici est livrée
> comme **valeur par défaut modifiable sans migration** — une ligne
> d'`app_settings` bornée par trigger, une ligne de référentiel, ou une règle
> JSONB validée par schéma. Jamais un seuil écrit en dur. Changer d'avis doit
> coûter un `UPDATE`, pas un déploiement.

## Décisions prises pour exécuter ce brief (toutes réglables)

| Sujet                     | Défaut                                                        | Où le changer                                  |
| ------------------------- | ------------------------------------------------------------- | ---------------------------------------------- |
| Essais par question       | 2                                                             | `app_settings.attempts_max_tries_per_item`     |
| Indice utilisé            | Compte juste, mais exclu des badges « sans aide »             | `app_settings.attempts_hint_counts_as_correct` |
| Chrono montré à l'enfant  | Non (mesuré, jamais affiché)                                  | `app_settings.attempts_show_timer_to_child`    |
| Abandon                   | 10 minutes d'inactivité                                       | `app_settings.attempts_abandon_after_minutes`  |
| Ce que voit le parent     | Agrégats + notions à revoir, pas le détail des réponses       | `app_settings.attempts_parent_visibility`      |
| Conservation des réponses | Réponses brutes agrégées puis supprimées à 12 mois            | `app_settings.attempts_raw_retention_months`   |
| Messages de l'avatar      | **Aucun texte libre de l'enfant** ; carte d'aide permanente   | ADR + schéma de `avatar_messages`              |
| Thèmes                    | Référentiel `themes` éditable, semé avec une liste provisoire | Table `themes`                                 |
| Avatar                    | SVG géométrique tokenisé, pièces débloquées par badge         | `app_settings.avatar_unlock_mode`              |
| Badges                    | Règles en JSONB validé, évaluées en SQL                       | Table `badges`, colonne `rule`                 |
| Abonnement                | Par compte, palier à 2 enfants, mensuel, 7 jours d'essai      | `app_settings` + prix Stripe par `lookup_key`  |
| Fin d'abonnement          | Progression consultable, exercices fermés                     | `app_settings.subscription_expiry_behavior`    |

---

## Brief original (à coller dans Claude Code)

### 0. Security fix first (own commit)

`/enfant/entrer` must build its redirect destination with `appUrl()`, not
`x-forwarded-host`. A forwarded header is attacker-controlled; the existing
allow-rule for redirect destinations must be the only path. Add a Playwright
case that sends a forged `x-forwarded-host` and asserts the redirect stays on
our own origin.

### 1. Milestones — three PRs, not one

This phase is too big for a single review. Ship it as three branches, each with
its own PR, pgTAP + Playwright green, screenshots and French report:

- **2a — content & play**: `themes`, `media`, `attempt_sessions`, `attempts`,
  exercise player (reformulation + comprehension), thematic texts, dys reading
  and speech synthesis, placement test, progress for child and parent.
- **2b — motivation**: `badges.rule`, `student_badges`, `avatar_items`,
  `avatar_messages`, avatar builder, badge gallery, notifications.
- **2c — subscription**: `subscriptions`, Stripe in test mode, paywall,
  webhook, parent billing screen.

Do not start 2b before 2a's PR is merged: badges read attempts, and a badge rule
written against a guessed `attempts` shape is a migration.

### 2. Settings, referentials, and the no-hardcoding rule for this phase

Extend `app_settings` with the phase-2 keys below. Add `app_setting_bool` and
`app_setting_text` next to the existing `app_setting_int`, same shape:
`security definer`, `set search_path = ''`, `execute` revoked from `anon` and
`authenticated`, a documented fallback. Keep the validation trigger's explicit
allow-list: an unknown key must still be refused, so that every product rule is
written down somewhere.

| Key                               | Type | Default     | Bounds / values          |
| --------------------------------- | ---- | ----------- | ------------------------ |
| `attempts_max_tries_per_item`     | int  | `2`         | 1–5                      |
| `attempts_hint_counts_as_correct` | bool | `true`      | —                        |
| `attempts_show_timer_to_child`    | bool | `false`     | —                        |
| `attempts_abandon_after_minutes`  | int  | `10`        | 1–120                    |
| `attempts_parent_visibility`      | text | `aggregate` | `aggregate` \| `detail`  |
| `attempts_raw_retention_months`   | int  | `12`        | 1–60                     |
| `placement_items_per_subject`     | int  | `12`        | 4–40                     |
| `placement_mastery_threshold_pct` | int  | `70`        | 50–95                    |
| `avatar_unlock_mode`              | text | `badge`     | `badge` \| `free`        |
| `notifications_quiet_hours_start` | int  | `21`        | 0–23                     |
| `notifications_quiet_hours_end`   | int  | `8`         | 0–23                     |
| `notifications_max_per_week`      | int  | `3`         | 0–14                     |
| `subscription_trial_days`         | int  | `7`         | 0–60                     |
| `subscription_tier_child_count`   | int  | `2`         | 1–12                     |
| `subscription_expiry_behavior`    | text | `read_only` | `read_only` \| `blocked` |

Every default above must be proven **adjustable** by pgTAP: set the value to
something else, re-run the rule, assert the new behaviour. A test that only
checks the default proves nothing about the hardcoding.

### 3. Tables

Same standard as phase 0 and 1, no exception: RLS enabled, deny by default,
privileges revoked then granted table by table and column by column, every
business timestamp through `app_now(parent_id)`, every `security definer`
function with `set search_path = ''` and qualified names, pgTAP tests that
attempt the forbidden access and assert it fails.

**`themes`** — `slug` (pk), `label` jsonb, `description` jsonb, `sort_order`,
`is_active`, `status`. Global (not per subject or level), one theme per text.
Migrate `texts.theme` (free text today) to `theme_slug` with a FK, mapping the
existing demo values in the same migration. Seed a provisional list and mark it
as provisional in a comment: the real list comes from Aïda and is an `UPDATE`.

**`media`** — images only. No audio: read-aloud uses the device's speech
synthesis, nothing is produced, stored or served (decided 2026-11-06). Columns:
`id`, `bucket`, `path`, `alt_text` jsonb (`fr` required — an image without alt
text is unusable with a screen reader, so make it a constraint, not a wish),
`width`, `height`, `byte_size`, `content_type`, `status`. Supabase Storage
policies: clients read only media attached to published content; staff write.

**`attempt_sessions`** — groups attempts into one run: `id`, `child_id`,
`kind` (`placement` | `practice` | `review`), `subject_code`, `level_code`,
`started_at`, `ended_at`, `result` jsonb, all dates on `app_now`.

**`attempts`** — one row per answer to one item, never per exercise:
`id`, `session_id`, `child_id`, `exercise_id`, `item_index`, `attempt_no`,
`answer` jsonb, `is_correct`, `hints_used`, `started_at`, `answered_at`,
`client_elapsed_ms`, `outcome` (`answered` | `skipped` | `abandoned`).
Rules:

- No stored score, no stored streak, no stored mastery level. Streaks, badges
  and progress are **computed in SQL** from attempts. A stored score goes stale
  the day a rule changes.
- `client_elapsed_ms` is client-reported and therefore untrusted: keep it for
  the parent's reading comfort view, never for a badge or an access decision.
  Server timestamps are the source of truth.
- A trigger refuses an `attempt_no` above `attempts_max_tries_per_item`.
- `abandoned` is set by a function reading `attempts_abandon_after_minutes`,
  not by the client.
- Writes are the child's own session only; a parent can read, never write.
- Retention: a SQL function `purge_attempt_details()` aggregates rows older than
  `attempts_raw_retention_months` into a per-child, per-notion summary and drops
  the raw `answer`. Ship the function and its pgTAP test in this phase; wiring a
  schedule can wait, but the function must exist and be proven.

**`badges.rule`** — add a `rule` jsonb column validated by a versioned JSON
schema (same pattern as `packages/content-schema` for exercise content). A rule
is data: `{"type": "correct_answers", "count": 50, "without_hints": true}`,
`{"type": "streak_days", "count": 7}`, `{"type": "subject_mastery",
"subject_code": "en", "threshold_pct": 80}`. One SQL function dispatches on
`rule.type` and returns whether a child has earned it. Adding a badge is then an
`INSERT` by Aïda, not a migration. Reject an unknown `rule.type` in the schema.

**`student_badges`** — `child_id`, `badge_code`, `awarded_at` (`app_now`),
`unique (child_id, badge_code)`. Awarded server-side by a function called after
an attempt is recorded; never writable by a client, even authenticated.

**`avatar_items`** — `key` (pk), `category` (skin, hair, outfit, accessory,
background), `label` jsonb, `svg_name` (a component key, **not** a file),
`unlock_rule` jsonb (null = free, or `{"badge_code": "..."}`), `sort_order`,
`status`. Rendered from design tokens: geometric SVG parts, no artwork, no
generated faces, no colour outside the token layers. When real illustrations
arrive they attach through `media` on the same keys — a data change, not a
rewrite. `avatar_unlock_mode = free` must make every item selectable without
touching the table.

**`avatar_messages`** — **messages authored by the app only** (encouragement,
nudges, explanations). The child never types free text to the avatar in V1: they
pick from proposed replies. Therefore no keyword detection, no distress
pipeline, no promise we cannot keep — a detection nobody reads at 11 p.m. is
worse than no detection. Columns: `id`, `child_id`, `message_key` (a
`ui_strings` key, so the wording stays editable), `params` jsonb, `shown_at`,
`reply_choice` (a key from a fixed list, nullable). Instead of detection, ship a
**help card** reachable at all times in child mode, listing the French helplines
from `ui_strings` (119 Enfance en danger, 3114 prévention du suicide, 15), with
no trigger, no logging of who opened it, and no alert. Write the ADR: it must
state plainly what we do **not** do, and why.

**`subscriptions`** — `parent_id`, `stripe_customer_id`,
`stripe_subscription_id`, `price_lookup_key`, `status`, `child_count`,
`current_period_end`, `cancel_at`, `trial_end`, `created_at`, `updated_at`.
**No client write, ever**, even authenticated: `revoke insert, update, delete`
from `authenticated`, and a pgTAP test that proves a parent cannot grant
themselves a subscription through the REST API. The Stripe webhook writes with
the service role, server-side only.

### 4. Screens

Mobile-first, neutral theme, warm grey background, every string from
`ui_strings`, logical CSS properties only, no hex, no arbitrary `px`.

**Child mode**

1. **Avatar builder** — pick per category, locked items shown as locked with the
   badge that unlocks them (never hidden: a locked item is a goal). Saves into
   `children.avatar`.
2. **Placement test** — per subject, `placement_items_per_subject` items of type
   `positioning`, adaptive only in the simple sense of stopping early once the
   result is unambiguous. Result written to `attempt_sessions.result` as a
   suggested level per subject, with `placement_mastery_threshold_pct`. It is a
   **suggestion**: the parent applies it from the parent area
   (`apply_placement_result`), and `children.level_code` never changes on its
   own.
3. **Exercise player** — `reformulation` and `comprehension` QCM. Answer →
   feedback → **the explanation is always shown**, right or wrong (the product
   checks understanding; a correct answer with no explanation teaches nothing).
   Second try governed by the setting. Keyboard-operable, `aria-live` feedback,
   visible focus, no timer on screen.
4. **Thematic text reading** — a text from `texts`, filtered by theme, subject
   and level. Reading controls persisted in `children.reading_preferences`: text
   size, line height, dys-friendly font, letter and word spacing, read aloud.
   Read aloud uses the Web Speech API (`SpeechSynthesis`), with adjustable rate
   and the spoken word highlighted; no audio file, no third-party request. If
   the device has no voice available, the controls degrade visibly and say so
   from `ui_strings` — never a silent dead button.
5. **Progress (child view)** — positive only: what was learned, what is next,
   badges earned, next badge in reach. No ranking, no comparison, no red.
6. **Badge gallery** — earned and not-yet-earned, with the rule in plain words.
7. **Help card** — always reachable, as described above.

**Parent area (behind the PIN)**

8. **Per-child progress** — aggregates governed by `attempts_parent_visibility`:
   time spent, subjects and notions to review, streak, badges. With `detail`,
   and only then, the answer-by-answer view. Default stays `aggregate`: the
   detail turns the product into surveillance and costs the child's trust.
9. **Placement result** — the suggestion, and one action to apply it.
10. **Notification preferences** — channel and frequency, within quiet hours.
11. **Billing** — current plan, trial end, renewal date, child count, cancel.
12. **Paywall** — what is free, what is not, upgrade.

### 5. Notifications

In-app first, email second, nothing else. A `notifications` table (outbox:
`parent_id`, `kind`, `payload` jsonb, `created_at`, `read_at`, `sent_at`) plus
per-parent preferences. Quiet hours and the weekly cap are enforced by a SQL
function reading the settings, on `app_now` — so a test account with a time
offset can prove a week of notifications in one run. No push in this phase, no
third-party analytics or tracker of any kind.

### 6. Stripe, test mode only

Ibrahima creates the Stripe account and puts the **test** secret key in
`apps/web/.env.local`; it is never committed and no live key exists in this
phase. Webhooks locally with `stripe listen`.

- Prices are created in the Stripe dashboard and referenced by **`lookup_key`**,
  never by a hardcoded `price_...` id: changing the price is then a dashboard
  change plus an `app_settings` update, not a deploy.
- Checkout is created server-side. The client never sees a secret key.
- The webhook is the only writer of `subscriptions`, with signature verification
  and idempotency on the Stripe event id (a replayed event must not double-write).
- Access control reads `subscriptions` **in Postgres** (an RLS-backed function
  such as `has_active_access(child_id)`), not in Next.js: iOS and Android will
  share it.
- `subscription_expiry_behavior = read_only` means progress and badges stay
  visible while exercises close. `blocked` closes everything but the billing
  screen. Both paths tested.
- 14-day withdrawal: implemented as a full refund within the window, triggered
  by Ibrahima from Stripe, not from our admin. Document it; do not build a
  refund button this phase.

### 7. Rules for this phase (unchanged from phase 0 and 1)

- Business logic lives in Postgres or Edge Functions. Next.js renders, submits,
  and calls. No badge, streak, access or price computation in the app.
- RLS on every new table, deny by default, referentials included.
- A parent reaches only their own children's data; clients read only `published`
  content.
- Every new DB error code mapped to a `ui_strings` key (continue the `OL0xx`
  series from `OL007`), never a raw error on screen.
- One migration per timestamped file in `supabase/migrations`, never edited
  afterwards.
- `pnpm i18n:pull` after adding strings; `fallback.fr.json` is generated, never
  hand-edited.
- WCAG AA contrast, full keyboard navigation, adjustable text size, dys-friendly
  font.
- Everything local. Do not touch the remote Supabase project, Vercel, or Stripe
  live mode without asking.

### 8. Quality gate per PR

- pgTAP: the forbidden access attempted and failing on every new table; each
  setting proven adjustable; badge rules evaluated; `attempts` triggers; the
  purge function; `has_active_access` in both expiry behaviours; no client write
  to `subscriptions`.
- Playwright against local Supabase: placement test → suggestion → parent
  applies it; an exercise answered wrong then right, explanation shown both
  times; reading controls persisted across sessions; a badge earned after the
  right number of attempts; family A cannot see family B's progress; paywall
  blocks and a test-mode subscription unblocks; forged `x-forwarded-host` does
  not redirect off-origin.
- Screenshots of every new screen at 375 px and 1280 px in
  `docs/screens/phase-2/`.
- ADRs: what `attempts` measures and why; no free-text channel for the child,
  with the help card instead; themes as an editable referential; tokenised SVG
  avatar; badge rules as data; Stripe prices by `lookup_key`; attempts retention.
- Update `TACHES.md`. Final report **in French**: what, why, how to test by hand,
  test results, deviations.

### 9. Do not

- Do not store a single new piece of personal data about a child. The rule stays
  first name + school level. Preferences are not identity.
- Do not store free text written by a child.
- Do not add analytics, advertising or any tracker.
- Do not generate or ship illustrated faces; geometric SVG from tokens only.
- Do not store a computed score, streak or mastery level.
- Do not write a threshold, price, delay or limit in code. If a number has a
  product meaning, it belongs in `app_settings` with its bounds.
