# Brief W1 — defects of the web administration found while porting it

Written by Claude (lead session) on 2026-12-26, not by Ibrahima. These defects were
found by reading the web for lots A2 and A3. The goal is his: the web and both apps
behave the same, and nothing Aïda types is lost or changed without a word.

Already fixed, do not redo: empty middle choice and changed type (PR 134), texts
beyond 1000 rows and search with a comma (PR 135).

## Web (`apps/web`)

1. **A write that changes zero rows says "saved".** Row level security refuses an
   update without an error. One shared helper: ask for the identifier back, an empty
   answer is `error.forbidden`. Use it for every staff update that has no proof
   today: contents, status, subjects, themes, badges, FAQ, interface texts,
   settings, media, plans, legal versions. Never select `*`.
2. **A value missing from a list is replaced by the first one.** Editing an exercise
   of a closed subject files it elsewhere. `SelectField` keeps the stored value as
   an option when the list does not have it.
3. **An emptied subject short label or theme description** is refused when English
   is filled. Same rule as Android: the whole field becomes null.
4. **Saving a question** keeps languages other than French and English.
5. **Deleting a question from its form** goes through `delete_content`, like the
   list. Drop the direct delete. If the direct `delete` right on `faq_items` then
   has no other use, remove it with a migration and a pgTAP test that proves the
   refusal; check first that `delete_content` does not depend on it.
6. **A badge without a rule** does not receive one silently.
7. **The badge sentence** names the subject when the rule is limited to one. Follow
   what Android shows. No new text key unless it cannot be avoided.
8. **Typed values lost after a refusal** on subjects, themes, badges and FAQ. Use the
   mechanism of phase F (`form-state.ts`), as exercises do.

## Web and Android

9. **A lesson section with only a title, or only a body, disappears on save.** Refuse
   instead, in every language, on the missing field, with an existing text key. A
   fully empty section stays ignored.
10. **An exercise with 5 or 6 choices loses the last ones.** The database allows six.
    Show as many fields as the exercise has, never fewer than four, never more than
    six, identifiers `a` to `f`. A new exercise still shows four.

iPhone gets 9 and 10 from its own session. Describe the exact behaviour you chose, in
a short paragraph of `docs/admin-natif-briques.md`, so that it can be copied.

## Added by the lead the same day (import and export)

11. **The export stops at 1000 rows without a word** (`export/[kind]/route.ts`): the
    API cuts every answer. Read by pages until an empty one, with a stable order, for
    the three kinds. A failed page, or unreadable correct answers, fails the export
    instead of handing over a partial file.
12. **An export that fails goes to `/admin/export`, which has no page.** Send it back
    to `/admin/import`, where the message is shown.
13. **A CSV that is not UTF-8 is imported with broken accents**, into published
    content when "update existing" is on. Decode strictly and refuse, with one new
    text that says to save as « CSV UTF-8 » in the spreadsheet. Key
    `admin.import.badEncoding`, French and English, migration
    `20261227210000_ui_strings_import_bad_encoding.sql`. Lot A4 reuses it.

## Rules

- Branch `fix/admin-web-defects` from an up-to-date `origin/main`. One pull request.
  Do not merge. No push to `main`.
- Tests: unit tests for the pure parts, browser tests for 1, 2, 5, 8 and 9. CI runs
  them. No Docker, no `supabase start`, no Gradle, no emulator on this Mac.
- A migration, only if point 5 needs it:
  `20261227200000_faq_items_delete_through_function.sql`. Never edit an existing one.
- Never write to the remote database. Never read, type or store a credential.
- No hard-coded text or colour. Do not touch `apps/ios` or `TACHES.md`.

## Done means

CI green, and a short final report in French: each of the thirteen points, done or not, how
it is proved, and the reason for anything not delivered.
