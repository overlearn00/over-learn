# Brief phase 4 — reçu d'Ibrahima, verbatim

Reçu le 2026-11-07. Recopié mot pour mot, sans traduction ni reformulation :
un brief relu plus tard doit être celui qui a été donné, pas celui que j'en ai
compris.

```text
Phase 3d audit approved: merge PR #8 into main, wait for green CI.

From now on, save every brief I give you VERBATIM in docs/ (docs/brief-phase-3.md did not contain my brief).

Then Phase 4 — tests & simulation, branch phase-4, one PR. Save this brief verbatim as docs/brief-phase-4.md.
1. Simulation tools in /admin (admin only, test accounts only, enforced in DB): create a test family (parent + children, flagged is_test_account); move a test account's time forward/back (app_time_offsets) with the current simulated date visible; open "view as this child" in read-only; reset a test family; one-click delete of demo content (exists).
2. The 7 scenarios as Playwright tests, end to end on the web: (1) sign-up → consent → child profile; (2) avatar → placement test → first exercises → explanations; (3) 7-day streak → badge → avatar item unlocked (via simulated time); (4) subscription → renewal → cancellation → expiry (Stripe test mode + simulated time); (5) second child → access unchanged; (6) account deletion removes everything; (7) staff import with errors → fix → publish → visible in child mode.
3. Fixes from the audit: neutralize CSV formula injection on export (prefix cells starting with = + - @ tab or CR); cap import rows in the DB (setting, default 2000); re-encode uploaded images with sharp instead of the hand-written metadata stripper; document an admin MFA recovery procedure (and allow 2 TOTP factors per admin).
4. Write docs/test-familles.md: how to run a session with 5 real test families on the local or a preview build (what to observe, a feedback form outline). Do not deploy anything without asking.
Final French report listing every brief item NOT delivered, with the reason.
```

## Audit de la phase 4 — reçu d'Ibrahima, verbatim

Reçu le 2026-11-07, sur la PR #9.

```text
Phase 4 audit — one blocking fix on branch phase-4, then CI, French summary. Do not merge until I approve.

`setup_test_family` accepts any existing parent: an admin (or a stolen admin session) could turn a REAL family into a test account — overwrite its PIN, insert a fake consent, then reset or time-shift its data. Also `createUser({ email_confirm: true })` accepts any address.
Fix, enforced in the DB:
1. Test accounts must use a reserved email domain (setting, default `@test.overlearn.fr` or `.test`); `setup_test_family` checks `auth.users.email` against it, and the admin action refuses any other address before calling `createUser`.
2. `setup_test_family` only accepts an account created less than 10 minutes ago with no children, no consent and no subscription.
3. `is_test_account` can never go from false to true on an account that does not meet both rules (trigger).
4. A setting `simulation_enabled` (default true locally, false in production config): all simulation functions refuse when it is false.
pgTAP tests: real parent refused, wrong domain refused, old account refused, simulation disabled refused. Update ADR 0033.
```
