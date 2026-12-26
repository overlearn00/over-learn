# Brief A3 — reference data and public site in the native administration

Written by Claude (lead session) on 2026-12-26, not by Ibrahima. His words:
« Je veux que le panel admin soit 100% parité entre web et les app ios et and...
Prend pas de raccourci. Prend le temps et fais moi bien les choses ».

One session does iPhone, another does Android, with the same behaviour. Each works
only in its own app folder. Start from `main` once lot A2 is merged.

## Read first

- `docs/plan-admin-natif.md`, `docs/admin-natif-briques.md`, ADR 0092, and the A1
  and A2 code of your platform. Reuse the bricks: list, filters, form, language
  picker, status buttons, delete with its reason, refusal, history.
- The web screens IN FULL before writing: `apps/web/app/admin/` `matieres`,
  `niveaux`, `themes`, `badges`, `avatar`, `textes-interface`, `faq`, `site`
  (pages and `actions.ts`), and `apps/web/lib/` `pilotage.ts`, `site-content.ts`,
  `media.ts`, plus `apps/web/components/badge-rule-form.tsx`.

## Deliver, for admin and editor

1. **Subjects**: list; edit the French label and short label, order, "offered".
   Never created nor deleted. An emptied short label is removed, not stored empty.
2. **Levels**: the twelve together, with cycle, published content
   (`content_coverage`), number of children (`children_count_by_level`), state.
   Open or close only. Show the "closed but has content" notice, and the number of
   children again next to the switch. An unavailable count says so, never zero.
3. **Themes**: list, create, edit, status transitions. Slug only at creation.
   Never deleted.
4. **Badges**: list with the rule in one sentence, create, edit, status, publish
   blocker. The rule comes from the three known kinds and nothing else; send only
   the fields its kind uses, exactly as `buildBadgeRule` does.
5. **Avatar**: list, unlocking badge, status only. No creation, as on the web.
6. **Interface texts**: search on key and value, language, cap of 60 with its
   notice, missing translations, edit with the French as reference, history (20).
   Saving is an upsert on `key,lang`. An empty text is refused. The database
   checks placeholders (OL061 to OL063) and roles (OL036): show its answer.
7. **FAQ**: list, languages filled in, create, edit in French and English, move
   up and down through `move_faq_item`, status, delete with its warning and
   reason. A new question goes last (highest rank + 10).
8. **Public site**: texts grouped by page (`SITE_GROUPS`), language, edit through
   the interface text screen, number of published questions, link to the FAQ.
   Banner image: admin only, published images only, empty is a real value. An
   editor sees the current choice without a control. Plans are A5: "not yet".

Then flip these entries in the single availability list and the dashboard links.

## Traps already found, do not copy them

- PostgREST cuts any answer at 1000 rows without an error, and there are 1187
  texts per language. Read `ui_strings` by pages, as the app already does for its
  own texts. The web had this defect (PR 135).
- In an `or(...)` filter, a comma or a parenthesis typed by the user splits the
  condition. Quote the pattern (PR 135).
- **An update refused by row level security changes zero rows and returns NO
  error.** The web re-reads only for levels. Fix it once in your gateway: `update`
  asks for the identifier back, and an empty answer is a refusal
  (`error.forbidden`). It then also covers A2. Never request `*`.
- After a refusal, the web loses what was typed on themes, subjects and badges.
  The apps keep it: that is what the form brick is for.
- Merging a translatable field keeps every other language, whatever its code.

## Tests

Pure logic in the module CI runs, same cases on both platforms: the three badge
rules and their sentence; emptied short label and description; merge keeping other
languages; more than 1000 texts; a search with a comma, a quote, a parenthesis;
update changing zero rows; rank of a new question; text groups by prefix; banner
rights by role. Plus UI tests in the style of A2, with screenshots on iPhone.

## Rules

- No business rule in the apps: the database decides, the app shows its refusal.
  A rule that exists only in Next.js is reported, not copied silently.
- Texts only from `ui_strings`, existing keys first. A new key: fr and en, straight
  apostrophes, one migration for your platform,
  `20261228100000_ui_strings_admin_native_a3_ios.sql` or
  `20261228110000_ui_strings_admin_native_a3_android.sql`. Tell the lead session
  before adding one. Existing migrations are never edited.
- Design tokens only, no invented colour, one coral button per screen, 44 pt / 48 dp
  targets, accessibility labels, text scaling, light and dark, RTL-safe, no italics,
  no capitals.
- `service_role` and Stripe keys never go into an app. No new Android permission.
- Never write to the remote database. Never read, type or store a credential.
- Machine: no Xcode or Gradle build, no simulator, no emulator, no Docker, no
  `supabase start` until the lead session says otherwise. CI compiles and tests. An
  iOS job cancelled with 0 steps means no Mac was available: `gh run rerun <id>
  --failed` once the run has ended. Group your pushes.
- Do not touch the other app, the web app, or `TACHES.md`. In the parity table, fill
  only your platform's column.
- Do not merge.

## Done means

One pull request against `main`, CI green, a line-by-line parity table for A3. Final
report in French, short: PR link, what was verified and how, what was NOT seen on a
real screen, and every point not delivered with the reason.
