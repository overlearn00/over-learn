# Brief — CI : fermer les trous iOS qui ne coûtent rien sur Linux

> Written by Claude for Ibrahima (`CLAUDE.md`: a brief written by Claude says so
> at the top). Decided on 2026-12-03, after Ibrahima answered « PR séparée » to
> the question of the missing iOS CI job. Orchestration:
> `docs/brief-orchestration.md`.
> **Queued behind iOS I2**: one worker at a time. Do not start this while
> `claude/ios-i2-espace-parent-993707` is open.

## 0. The premise, corrected first

The question Ibrahima answered was asked on a wrong reading. `ci.yml` carries a
comment saying the job that consumes the `ios` path filter « n'existe pas encore
(il arrive en I1, cf. ADR 0054) ». That comment is **stale**: ADR 0054 was
revised the day it was written, and its decision now reads **« Aucun job iOS chez
GitHub Actions. Jamais, à aucun moment du plan. »** — one macOS minute counts ten
against the free quota, and the paid Apple Developer account already exists, so
Xcode Cloud (included compute hours) takes iOS compilation instead.

So this PR **does not add a macOS job**. Adding one would contradict a merged ADR
and burn the month's quota in a single run. What it does is close the two real
gaps that cost nothing on Linux, and stop the repository from lying about the
decision.

## 1. What to deliver

1. **`pnpm ios:sync` runs in CI.** `scripts/check-ios-sync.mjs` is the barrier
   that catches a Swift-side copy drifting from its source: the ten font files
   and four licence texts copied from `apps/web/app/fonts/`, and the
   `Tokens.swift` symlink still pointing at
   `packages/design-tokens/generated/Tokens.swift`. It is in `pnpm verify`
   locally, and **nowhere in `.github/workflows/ci.yml`** — so a font updated on
   the web side and not on the iOS side would ship two different renderings of
   the same product, and no GitHub run would say a word. Add it to the `quality`
   job (Linux, no dependency beyond the `pnpm install` already there), next to
   the other drift checks. Note that the `database` job already covers the
   `fallback.fr.json` copy via `pnpm i18n:pull` + `git diff --exit-code`: that
   one stays where it is, because it needs a live database and `quality` has
   none. Say in a comment why the barrier is split across two jobs.
2. **The stale comments stop contradicting ADR 0054.** Three places:
   - `.github/workflows/ci.yml`, the `changes` job header — the `ios` output
     lights **nothing**, by decision; it stays because it makes the trace
     readable (it is what explains why `e2e` was skipped on an `apps/ios/`-only
     PR) and because removing it would drop cases from
     `filtre-chemins.test.sh` for zero minutes saved;
   - `.github/filtre-chemins.sh`, header lines 7–10 (« job à venir en I1 ») and
     the `apps/ios/*` case comment (« Le répertoire n'existe pas encore ») —
     `apps/ios/` exists since I1 and the filter has now run on real changes;
   - anywhere else `grep -rn "ADR 0054" .github/ docs/` shows the first version's
     promise of a macOS job.
     Each corrected comment must say what is true now: no iOS job here, ever;
     Swift is proved locally and pasted into the PR (ADR 0057), then by Xcode
     Cloud once Ibrahima connects it.

## 2. Constraints

- **Linux only.** No `macos-latest`, no `xcodebuild`, no `swift` step. If you
  think a macOS job is needed, stop and report instead of adding one.
- Every job in `ci.yml` keeps its draft guard
  (`github.event.pull_request.draft != true`), and every job downstream of a
  skippable job keeps an explicit `if:`. `bash .github/forme-des-workflows.test.sh`
  and `bash .github/filtre-chemins.test.sh` check both and already run as the
  first step of `quality`: they must stay green.
- Do not touch `deploy.yml`, the `marqueur` job, or ADR 0056's tree-reuse
  mechanism. A comment fix is a comment fix.
- No new workflow file, no new action, no permission widened.
- Nothing else in this PR: no iOS code, no migration, no `ui_strings`.

## 3. Optional, only if it is one line and obvious

A mechanical check that no workflow ever introduces a macOS runner — a `runs-on:
macos` grep in `.github/forme-des-workflows.test.sh`, with a comment naming
ADR 0054 as the reason. Add it only if it fits that file's existing style and
its test stays a second long; otherwise leave it out and say so.

## 4. Tests and evidence

- `bash .github/forme-des-workflows.test.sh` and
  `bash .github/filtre-chemins.test.sh` — paste both outputs.
- `pnpm ios:sync` — paste the output, and paste it once more after deliberately
  touching one byte of a copied font or breaking the `Tokens.swift` symlink, to
  show the barrier actually fails (then restore it). A barrier nobody has seen
  fail is not a barrier.
- `pnpm verify` green.
- Draft PR against `main` with all of the above; mark it ready at the end — one
  GitHub run.

## 5. After the merge

Confirm on the Recette run that `migrate=success` **and** `deploy=success`, and
that `quality` shows the new `pnpm ios:sync` step as passed. A workflow change
that skipped the deploy is the one failure mode this PR could introduce.

## 6. Human gates — for Ibrahima, not for the worker

ADR 0054 parks two questions for the end of I1, and I1 is merged:
connecting **Xcode Cloud** to `overlearn00/over-learn` (it grants Apple's GitHub
app read access to the repository), and the **Team ID** to put in
`apps/ios/Config/Overlearn.xcconfig` (`DEVELOPMENT_TEAM` — ten characters, not a
secret). Neither belongs to this PR. Ask, do not decide, and never type an Apple
identifier, password or one-time code.

## 7. Report (French, short)

What a GitHub run now catches that it did not, the pasted barrier outputs
(including the one that fails on purpose), every point of this brief not
delivered and why.
