# Brief A5 — follow-up and system screens in the native administration

Written by Claude (lead session) on 2026-12-26, not by Ibrahima. His words, same day:
« Je veux que le panel admin soit 100% parité entre web et les app ios et and...
Prend pas de raccourci. Prend le temps et fais moi bien les choses », and, about the
three actions that need a secret key: « Oui, par le site ».

Read first: `docs/plan-admin-natif.md`, `docs/admin-natif-briques.md` (section « Les
trois gestes qui passent par le site »), ADR 0092, ADR 0093, and on the web:
`app/admin/{familles,journal,reglages,mentions,formules,equipe,simulation}/`,
`lib/{pilotage,plans,plan-price,simulation}.ts`. The web page is the reference: same
columns, order, limits, sentences and refusals. This brief only says what a port could
miss.

One session per app. The Android session also does section 0.

## 0. One more server entry point (Android session, first, its own pull request)

`/admin/formules` shows whether each plan matches Stripe. It reads Stripe with the
secret key, so an app cannot know. Without it, the app would show a plan as fine while
its payment is refused.

- `POST /api/admin/formules-etat`, no useful body, through `adminEntry` like the three
  others: same access rules, same refusals, read only.
- It answers, per plan code, `synced`, `unsynced` or `null`, and whether Stripe is
  configured. Never a key, never a Stripe object, never an amount.
- Move the calculation out of `formules/page.tsx` into one shared function that the
  page and the entry point both use.
- Tests like those of the three others. Add it to ADR 0093 and to the contract table
  in `docs/admin-natif-briques.md`.

The success format is `{"ok": "<key>"}` for the three others. This one returns data:
write its exact shape in the contract, and keep `{"error": "<key>"}` for refusals.

## 1. Families (administrator, support)

- Search by EXACT address, through `find_family`, only when the person asks: never
  while typing. Each call is written in the audit log.
- Show what the function returns and nothing else: consent, subscription, first names
  and levels, test account. Never the work of the child.
- "Not found" and "could not read" are two different messages. The web shows the first
  for both: fix the web too.
- The address and the result stay in memory, for this screen only. No log, no draft
  kept after leaving the administration.

## 2. Audit log (administrator)

The last hundred lines, with subject, detail, author and date WITH time, as
`auditSubject` and `detail` do. An action the app does not know shows a readable
fallback, never the raw key.

## 3. Settings (administrator)

- The screen knows NO bound and no key: `app_settings.editor` says which field to draw.
  Seven kinds: `int`, `bool`, `enum`, `text`, `roles`, `media`, `email`. A setting with
  an unknown kind shows its value, read only.
- `readonly` and `media` are never sent. `admin` is always in a list of roles.
- An empty e-mail address is a value; an empty text is not.
- Re-read the setting before writing: its kind comes from the database.
- Each setting saves alone. Several unsaved changes must not be lost by saving one.

## 4. Legal versions (administrator)

- List, creation as a draft, correction of a draft, publication. A published version is
  frozen: no field, no button.
- Correcting keeps the other languages, from a row read just before.
- **Publishing asks every parent for consent again and cannot be undone.** Confirmation
  screen with `admin.legal.publish.warning`, type and version named, danger button. If
  the draft on screen has unsaved changes, refuse to publish until they are saved.
- No test and no walkthrough ever publishes on the real project.

## 5. Plans (administrator)

- List with price, state, demo, Stripe state (section 0), current price identifier;
  create, edit, activate, move, delete with its blocker, align.
- Saving goes straight to the database, then calls `/api/admin/formule-stripe`. Two
  results, two sentences: a plan saved but not aligned is saved, and the screen says
  what is missing.
- Amount: comma or dot, spaces of every kind, two decimals. Convert to cents without
  floating point. Port the web's tests.
- If the state cannot be read, say so. Never show "synchronised" by default.
- Moving: re-read the order just before; equal ranks are separated first.
- Android: this is price management for the team, not a purchase. Nothing here may be
  reachable from the family side. Same on iOS.

## 6. Team (administrator)

- List with address, role, since when; warning when there is one administrator left.
- Invite: `/api/admin/invitation`. Two successes: invited, or role given to a known
  account. After a lost answer, re-read the list before offering to try again.
- Remove a role: `revoke_staff_role`, with confirmation naming the address. The web has
  no confirmation there: add one if it exists as a shared component, otherwise report.
- Somebody who removes their own role leaves the administration at once.

## 7. Simulation (administrator)

- Tools closed: the sentence, and nothing else.
- Create a family: `/api/admin/famille-test`. As many child rows as
  `max_children_per_account` allows, three at most. The password and the parental code
  are secure fields, never in a draft, in a saved screen state, in a log, or in a
  capture; cleared after the call, whatever the answer.
- Both dates, real and simulated, from the database. Change the offset, back to real
  time, reset with confirmation.
- Delete the demonstration content, with confirmation, and the four numbers after.
- Child view, read only, with the SAME avatar component as the child's screen.

## Also in this lot

- Every "Pas encore dans l'application" disappears. Remove the sentence if nothing uses
  it any more, and list anything still carrying it.
- Android: reading a very large file can end in `OutOfMemoryError`, which
  `FichiersDuSysteme.proteger` does not catch. Refuse the file with the usual message.

## Rules

- No secret key, no Stripe and no service client in an app. The site's address comes
  from the build settings; empty, the buttons that need it are hidden and the screen
  says why.
- The token goes in the `Authorization` header only, to that address only, over HTTPS,
  and redirects are not followed. Never logged.
- A write that changes zero rows is a refusal. Same roles as the web menu, checked when
  the screen opens. Child mode keeps the administration closed.
- No hard-coded text or style, no invented colour, targets of 44 points or more.
- New texts in ONE migration, only if really needed, written by the Android session,
  dated after `20261229100000`. Send me the keys so that iPhone can use them.
- Tests of the rules without a device, and screen walkthroughs with captures on iOS.
  Nothing heavy on the Mac: CI does it.

## Done means

One pull request per app, CI green, the table "A5, line by line" added to
`docs/plan-admin-natif.md`, and a short report in French with what is not delivered and
why. Do not merge.
