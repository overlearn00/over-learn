# Brief — mode gratuit des Actions, et le compte Apple payant

> Brief reçu d'Ibrahima le 29/11/2026, recopié **verbatim** (règle `CLAUDE.md`).
> Il suit le deuxième texte de `docs/brief-sql-avant-swift.md` : la facturation
> d'Actions ne repart pas tout de suite, le quota gratuit devient la contrainte,
> et le compte Apple Developer payant — que le plan iOS plaçait en I7 — existe
> déjà.

## Texte reçu

We stay on GitHub's free Actions quota. Until it resets, keep working locally (lot 2 B + C, then I1) with full local test runs; no merge until CI runs again.
Free-mode rules from now on:
1. Open every PR as a draft; CI must not run on draft PRs (pull_request types incl. ready_for_review, jobs skipped when draft). Run the full suite locally, paste the results, then mark the PR ready: that triggers the single GitHub run.
2. iOS: build and test locally only (xcodebuild test), never on GitHub macOS runners.
3. Artifacts: retention 3 days for Playwright reports, markers stay 30 days.
4. Add this to PR #33 and add a "budget minutes" section to docs/environnements.md (estimated minutes per PR, monthly limit, where to check).

Apple: Ibrahima already has a paid Apple Developer account. Update ADR 0054: Xcode Cloud (included compute hours) becomes the iOS CI once I1 builds; connecting it to the repository is Ibrahima's decision, ask him at the end of I1. Signing: Ibrahima signs in to Xcode himself (never type Apple credentials); ask him for his Team ID and keep it in the xcconfig (it is not a secret). Propose a bundle identifier in the I1 ADR.
Report in French.

## Ce que ce texte change, point par point

| Point du brief | Où il atterrit |
| --- | --- |
| Travailler en local : lot 2 (B + C), puis I1 | deux sessions séparées, suite complète jouée en local |
| Toute PR ouverte en brouillon, CI sautée tant qu'elle l'est | `ci.yml` sur la PR 33 (ADR 0057) |
| iOS compilé et testé en local seulement | ADR 0054 révisé : aucun coureur macOS chez GitHub |
| Rétention : 3 jours pour Playwright, 30 pour les marqueurs | `ci.yml` sur la PR 33 |
| Section « budget minutes » | `docs/environnements.md` sur la PR 33 |
| Compte Apple payant, Xcode Cloud dès que I1 compile | ADR 0054 révisé |
| Brancher Xcode Cloud sur le dépôt | **décision d'Ibrahima**, à lui demander à la fin de I1 |
| Signature : Ibrahima se connecte lui-même à Xcode | ADR 0054 révisé ; aucun identifiant Apple tapé par Claude |
| Team ID dans l'`xcconfig` (ce n'est pas un secret) | à demander à Ibrahima ; I1 pose la clé, la valeur suit |
| Identifiant de paquet (bundle identifier) proposé | ADR de I1 |
