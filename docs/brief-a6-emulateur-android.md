# Brief A6 Android — jouer les tests d'interface sur un émulateur, et voir l'administration

> Rédigé par la session de tête (une session Claude), pas par Ibrahima. Reçu le
> 2026-12-27 et recopié tel quel.

New lot for you, A6 Android: play the instrumented tests on an emulator at GitHub, and look at the admin screens for the first time.

Why: no Android admin screen has ever been seen running. The Mac has 17 GB free, below our 30 GB limit, so nothing can run locally. ADR 0074 refused an emulator in CI because of the minutes and of flaky starts. The repository is public now, so standard runners are free, and Linux runners offer KVM. That ADR asks for a new ADR the day an emulator becomes necessary: this is that day.

Start from a fresh `origin/main` on a new branch `ci/android-emulator`. Your worktree is in detached HEAD on work that is already merged.

What to do:

1. A separate job in `ci.yml`, pull requests only, with the draft guard and the same path filter as `android`. Never in `deploy.yml`, never in the needs of `marqueur`. Enable KVM, install the system image with the SDK tools already on the runner, start the emulator headless, wait for the real boot, turn animations off, run `:app:connectedDebugAndroidTest`. No secret, no address, no key. Prefer the SDK tools to a third-party action; if you need one, pin it by commit and say why. Give the job a time limit. Split the suite in parallel pieces only if one run takes more than about 20 minutes.
2. Every existing test plays, not only the admin ones. No blind retry of a failing test: a flaky one is understood or reported.
3. Screenshots of every admin screen, as an artifact, named like those of the iPhone (`admin-...`), so that I can compare the two side by side: home, content lists, editor, preview, history, images, import and its report, export, subjects, levels, themes, badges, avatar, interface texts, questions, site, families, journal, settings, legal texts, plans, team, simulation, security. Write the missing tests. Use the light theme and a common phone size.
4. Look at the captures yourself. Fix the display and behaviour defects you find in the app. No invented colour, no hard-coded text, targets of 44 px at least, one accent per screen.
5. ADR 0094 (check the number is free) amending 0074, with the time actually measured, and the table in `apps/android/LISEZ-MOI.md`.
6. In `docs/plan-admin-natif.md`, say what has now been seen on an emulator.

Rules: no local Gradle, no local emulator, and leave alone the emulator already running on this Mac, it belongs to another project. No write to the remote database. Nothing in `apps/web`, `apps/ios` or `supabase`: another session works there at the same time and also touches the plan document, so keep your edits there small. Do not write in `TACHES.md`. No signing, no release bundle.

Done means: PR open, whole run green with the emulator job, captures available, and a short report with the run number, the defects found and fixed, and what you left out and why. I look at the captures, then I merge.
