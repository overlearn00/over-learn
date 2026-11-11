# Brief — Recette manuelle (verbatim)

> Brief reçu d'Ibrahima le 11 novembre 2026, recopié mot pour mot.

Manual end-to-end acceptance run on the LIVE Recette (https://over-learn.vercel.app), driven by you in a visible browser while Ibrahima watches. Save this brief verbatim as docs/brief-recette-manuelle.md first.

TOOLING
- Use a visible browser you can drive step by step (Playwright MCP). If it is not available, stop and tell Ibrahima how to install it.
- Use a dedicated browser profile outside the repo; never commit it.

HARD RULES
- Never type a password, an MFA code or Ibrahima's own parent PIN: open the page, say what is needed, wait for Ibrahima. The disposable test family's PIN may be given to you in chat; use it only for that account.
- Destructive tests (wrong-PIN lockout, time simulation, account deletion) ONLY on the disposable test family account, never on Ibrahima's account.
- Every record you create is tagged "[QA]" in its title/name. Never edit or delete content you did not create (Aïda may be working). At the end, archive or delete every [QA] record and list what you removed.
- Stripe: test mode only. If Stripe is not configured, note the checkout as "not testable" and move on.
- Do NOT fix anything during the run. Observe, record, continue. Fixes come in a separate PR after Claude's audit of the report.
- Each scenario at 1440 px; the key screens also at 375 px; note dark mode issues when you see them.

FIRST: list from the codebase every user-facing feature, every admin screen and every import/export path (content import, any CSV/JSON export, data export for families if it exists), and add anything missing below to your checklist.

CHECKLIST (A to Z)
A. Public site, signed out: home, établissements, pricing (reads `plans`), FAQ (order matches /admin/faq), legal pages, language switch, demo page (on and off via demo_mode_enabled), sign-up closed message, 320 px width, keyboard-only navigation of the home page.
B. Auth: wrong password message, sign in, sign out, password reset form (email not deliverable: just check the screen), staff MFA prompt.
C. Disposable family: onboarding (consent + terms version, PIN creation), create / edit / delete a child, "Qui joue ?", parent PIN lock, wrong PIN up to rate limit (check the message and the unlock delay), "Code oublié" screen, reading preferences, subscription page, time simulation on a test account (streak and badge after simulated days), account deletion (delete_account) and check the account can no longer sign in.
D. Child mode (Ibrahima's family, child Lina): daily series, wrong then right answer, two wrong answers then revealed answer, hints if any, explanation, "Relire le texte" round trip, end screen, "Faire une autre série", text and lesson reader (pagination, A−/A+, dys font, word tap, Écouter), reading settings persist, avatar editor save, badges, help page (tel: links), progression numbers vs what you did, positioning test, exit child mode → PIN, /admin and /espace-parent blocked while in child mode.
E. Admin (Ibrahima signs in with MFA): dashboard numbers vs lists, coverage grid; for EACH exercise type (reformulation, comprehension, positioning): create [QA] with explanation, schema validation errors, draft → review → published → archived, scheduled publish_at, revision history + restore, check the child side sees only published; texts and lessons CRUD; media upload with alt text, use as home hero, then clear it; themes, subjects, levels, badges, avatar items; ui_strings: edit fr and en, ICU errors (unbalanced braces, plural without other, unknown placeholder), delete a [QA] key, check the public site changed without deploy; FAQ: create, reorder, publish, unpublish, delete; /admin/site; settings; formules: create a [QA] inactive plan, edit, sync status badge, never activate it; équipe (read only unless a test staff account exists); journal: every admin action above appears; families lookup audited.
F. Import / export: for each path found: valid file, file with errors (errors reported per row, nothing half-imported), duplicate import, export then re-import round trip. Use [QA] data only.
G. Negative checks from the UI: a family account typing admin URLs, another child's id in a parent URL, child mode bypass attempts.

REPORT (in French): docs/recette-manuelle-2026-11-11.md, one table row per check: area, step, OK / KO / not testable, what you saw, severity (bloquant / gênant / cosmétique), screenshot path for every KO (docs/screens/recette-manuelle/). Then the bug list sorted by severity, then the cleanup list. Open a docs-only PR with the report and screenshots, merge it after green CI (overlearn00), and stop.
