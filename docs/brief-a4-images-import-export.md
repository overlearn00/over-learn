# Brief A4 — images, import and export in the native administration

Written by Claude (lead session) on 2026-12-26, not by Ibrahima. His words, same day:
« Je veux que le panel admin soit 100% parité entre web et les app ios et and...
Prend pas de raccourci. Prend le temps et fais moi bien les choses ».

Read first: `docs/plan-admin-natif.md`, `docs/admin-natif-briques.md`, ADR 0082, ADR
0092, and on the web: `app/admin/medias/`, `app/admin/import/`, `app/admin/export/`,
`components/import-panel.tsx`, `lib/{image,media,csv,xlsx,export-sheet}.ts`.

## Decision: no server entry point

The plan left this open. The database already does the work, with the session of the
staff member: `content_import_columns`, `validate_content_import`, `import_content`,
`staff_exercise_answers`, the `media` table and the private `media` bucket, all behind
`is_staff()`. The app cuts the file into rows and draws the report; it validates no
content rule itself. Record the decision in the plan.

## 1. Images

Same screen as the web: list with thumbnail, description, status, blocker, status
actions; add; correct the description; delete (administrator only, with confirmation).

- **Thumbnails** by signed URL, one call for the list, one hour. Never a public URL.
  An image that cannot be read shows `admin.media.notReadable`, not a broken picture.
  No thumbnail on disk: these can be drafts.
- **Picking**: the system photo picker, and the file picker. No new permission.
- **Cleaning on the device, before anything is sent.** Decode the pixels, apply the
  orientation, write a new file. Never copy the original bytes, never copy metadata.
  Bound the decoded size (30 million pixels) BEFORE allocating: read the dimensions
  first and decode at a reduced size.
- **A phone photo is HEIC and weighs more than two megabytes.** The web refuses both;
  a refusal here would make the screen useless. The app accepts what the system can
  decode, and reduces until the RESULT is under 2,097,152 bytes. JPEG quality 82
  first, then smaller dimensions. Keep PNG when there is transparency. The recorded
  type, size, width and height are those of the file sent, never of the original.
- **Path**: port `mediaPath`, with its tests. A picker name can hold a first name or a
  date: keep the web rule for a file, and use `image` as the stem for a photo that
  comes from the library.
- **Order**: file, then row, as a draft; if the row is refused, remove the file.
  Deleting: row first, then file. If the file then cannot be removed, say so in the
  log only: the row is gone and the image is no longer reachable.
- Correcting a description keeps the other languages, from a row read just before.
- **Finish what earlier lots left open**: thumbnail in the image choice of a text
  (A2) and of the home banner (A3).

## 2. Import

Three kinds: texts, exercises, lessons. Same steps as the web: choose, automatic
check, report, confirm, result.

- Port `parseCsv` and `csvToObjects` exactly, with the web tests: BOM, `;` `,` or tab,
  quotes, line breaks in a cell, doubled quotes, formula apostrophe, headers.
- "Update existing" is off by default and is read by both calls. Changing it discards
  the report. On the web the file must be chosen again; keep it here and check again.
- What is imported is EXACTLY what was checked: same rows, same option, kept from the
  check. A double tap imports once.
- `published_updates` is shown before the confirm button, as on the web.
- **A file that is not UTF-8 is refused.** The web decodes it anyway, and every accent
  becomes a replacement character, written into published content if "update" is on.
  Refuse with `admin.import.badEncoding`, created with the web fix in lot W1.
- Refusals from the database go through the existing error mapping, not raw messages.
- Read the file off the main thread, with a size limit before reading.

## 3. Templates and export

- Three templates, columns from `content_import_columns`, same example rows as the web.
- Six exports: three workbooks, three CSV files. Same columns, same values, same
  formula protection. Port `buildCsv` and `buildXlsx` with their tests. No library: a
  small ZIP writer is enough; entries may be stored without compression.
- **The API cuts every answer at 1000 rows without a word.** Read by pages until an empty
  one, with a stable order, for texts, lessons and exercises. A failed page fails the
  export: never hand over a partial file. If the correct answers cannot be read, fail
  too, instead of an empty column.
- An exercise with five or six choices does not fit in the four columns of the file.
  Do not cut it silently: tell how many exercises are concerned before the file is
  handed over. Say in your report if you find a better rule; do not change the columns.
- The file goes to the place the person chooses (system save or share sheet). The
  temporary copy lives in the private cache, out of backups, and is deleted after.

## Texts and migration

Reuse the existing keys. New ones only for: choices beyond four, description
of the native image limit (the web hint says two megabytes at most). One
migration for BOTH apps, written by the Android session, which goes first:
`20261229100000_ui_strings_admin_native_a4.sql`, French and English, straight
apostrophes. The iPhone session writes none. Never edit an applied migration.

## Tests

Pure parts in unit tests: file reading, templates, workbook (open the archive again and
read the cells), path, reduction rule, page reading, import state (option changed,
double tap, refused rows, lesson discarded as a whole). For the image, a test with a
real JPEG that carries a position and an orientation: the sent bytes hold neither, and
the picture is upright. Screens: editor without a delete button, refusal kept visible.

## Rules

- One session per app, one pull request each, from an up-to-date `origin/main`. No
  merge, no push to `main`. Do not touch `TACHES.md` nor the other app.
- No local Gradle or Xcode build, no emulator, no simulator, no Docker on this Mac.
  CI is the proof.
- Never write to the remote database. Never read, type or store a credential. No
  `service_role` in an app. No new permission, no new dependency without a reason
  written in the pull request.
- No hard-coded text, colour or size. One accent per screen. Touch targets of 44.

## Done means

CI green, the A4 lines of the parity table filled for your app, and a short final
report in French: what was not seen on a screen, what is not delivered and why.
