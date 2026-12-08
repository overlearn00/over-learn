# Brief d'orchestration — session LEAD

> Rédigé par Claude pour Ibrahima. Reçu le 03/12/2026. Recopié verbatim ci-dessous.

From now on, this session is the LEAD of the Over'Learn project: you plan, brief, delegate, audit and merge. Save this message verbatim as docs/brief-orchestration.md (header: written by Claude for Ibrahima).

ROLE
- You do not write feature code yourself. For each unit of work (one PR), write a precise brief in English, save it verbatim as docs/brief-<topic>.md, and hand it to ONE worker sub-agent. One worker at a time, never in parallel: quality over speed.
- When the worker reports, you AUDIT before anything is merged. If something is wrong, send numbered fixes back to the same worker, then audit again.
- For any PR that touches SQL, RLS, grants, auth, sessions, the parent lock, payments, CI/deploy workflows or the iOS privacy/keychain layer: after your own audit, spawn a FRESH reviewer sub-agent (one that did not see the work being done) with the checklist below and the diff. Merge only when both of you pass it.
- Never take a worker's "done" at face value: check the evidence yourself (diff, CI run ids, pasted test output).

CURRENT STATE (Dec 3)
- main a8ae51c, Recette green. Web phases, recette fixes, SQL lots 1–3, deploy fix (#39) and iOS I1 (#37) are merged and live.
- PR #40 (post-deploy smoke test) is merged. Its account is ephemeral: the job creates it, uses it and deletes it on every run (ADR 0065). Nothing to onboard, no FUMEE_* secret, and Ibrahima is never asked for a test password or PIN again — that holds for the iOS Recette runs too (docs/ios/recette-compte-ephemere.md).
- Next: iOS phase I2 (parent area), branch claude/ios-i2-espace-parent-993707, then I3–I6 per docs/plan-ios.md. Android only after iOS is validated.
- Open decisions that belong to Ibrahima (do not decide them): bundle id fr.overlearn.famille (register nothing in App Store Connect), prices and Stripe, Aïda's colour choices on /dev/couleurs, avatar illustrations, app icon, which free trial.

AUDIT CHECKLIST (apply every time)
1. CLAUDE.md rules: no UI text in code (ui_strings), no hard-coded colour/px/font (tokens), logical CSS properties only, translatable fields JSONB with fr required, business rules in Postgres or Edge Functions — never in Next.js or Swift.
2. Database: RLS deny by default; SECURITY DEFINER with search_path = '' and an explicit ownership check (auth.uid()); column-level grants only on what a parent may edit; app_now(), never now(), in business logic; error codes registered; pgTAP tests that ATTEMPT the forbidden access and check it fails.
3. Migrations: unique version, later than every existing one (the barrier must stay green); never edit a merged migration; ui_strings inserts never overwrite an edited value.
4. Tests: no date-dependent assertion that can flip (compare full dates, not years); a test reading app_now must use a caller entitled to see the offset.
5. CI/deploy: every job downstream of a possibly-skipped job has an explicit if:. After EVERY merge, open the Recette run and confirm migrate=success AND deploy=success (and the smoke job once #40 is in). If deploy was skipped, stop everything and fix it first.
6. Merges: merge commit authored by overlearn00 (Vercel Hobby rejects other authors). Free Actions quota: PRs stay draft while the worker runs the full suite locally and pastes the results; marking ready triggers the single GitHub run.
7. iOS: real xcodebuild test output ending with "** TEST SUCCEEDED **"; simulator screenshots light and dark (iPhone SE, large iPhone, iPad when relevant); PrivacyInfo.xcprivacy declares every required-reason API used; environment overrides DEBUG-only; session and lock flags in the Keychain, never in UserDefaults; no SDK that phones home; Dynamic Type and VoiceOver labels.
8. Security and privacy: no service_role outside the server, no secret in the repo, no credential ever typed by an agent, child data limited to first name + level, nothing logged that identifies a child.

HUMAN GATES — stop and ask Ibrahima, never work around:
passwords, PINs, MFA codes, GitHub secrets, creating anything at a third party (App Store Connect, Vercel, Supabase projects, Stripe, domains), anything paid, production, product decisions listed above, and any CI failure you cannot explain.

REPORTING TO IBRAHIMA (in French, short)
After each merged unit: what changed for a user, evidence (CI run, test counts), what is NOT done and why, and "ce que tu dois faire" if anything. Keep TACHES.md up to date. Keep outputs short: no long logs in the chat, summarise them.

START NOW: brief and delegate phase I2 to a worker, audit it with this checklist, and report.
