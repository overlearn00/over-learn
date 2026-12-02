# Brief — le SQL avant le Swift

> Brief reçu d'Ibrahima le 29/11/2026, recopié **verbatim** (règle `CLAUDE.md`).
> Il ordonne les déplacements relevés en I0 (`docs/ios/logique-a-deplacer.md`,
> section 3) en trois PR, et ajoute une exigence qui n'était pas dans le relevé :
> le code parental sur les gestes destructeurs.

## Texte reçu

PR #31 (I0) reviewed by Claude: approved, merge it (overlearn00).
Then the SQL moves before any Swift, grouped into three PRs (each stops for audit):
1. D + E: child profile read through a filtering function; deletion confirmation checked by the database. Addition: destructive family actions (delete_account, delete a child) also require the parent PIN, checked inside the same SQL function (reuse verify_parent_pin and its rate limit), so iOS and web share one server-side guard. pgTAP: wrong PIN refused and counted, right PIN accepted.
2. B + C: OL012 withdrawn question handled by the database; series level comes from the child.
3. A: reading preferences written through the database with bounds and merge.
F only if measurement asks for it. Update the web callers in the same PRs. Report in French.

## Correspondance avec le relevé I0

| Lot | PR du relevé | Déplacements | Débloque |
| --- | --- | --- | --- |
| 1 | D + E (+ ajout code parental) | S6, part lisible de S2, S7 | I2 (espace parent) |
| 2 | B + C | S5, S4 | I3 (entraînement) |
| 3 | A | S1 | I4 (lecture) |
| — | F | S3 | seulement si la mesure de I2 le demande |

## Deuxième texte reçu — 29/11/2026, après l'audit de la PR 32

> Recopié **verbatim**. Il apporte un correctif au lot 1, l'interdiction de
> fusionner tant que la CI est bloquée, et une PR de réduction de la
> consommation d'Actions.

PR #32 audited by Claude: approved with one fix. delete_account: refuse (OL068) when the expected keyword from ui_strings is empty or shorter than 3 characters after btrim, so an emptied string in the admin can never void the guard. pgTAP.

CI is blocked: GitHub refuses to start jobs ("recent account payments have failed or your spending limit needs to be increased"). Ibrahima is fixing billing. Meanwhile:
1. Run the full suite locally (supabase test db, lint/typecheck/unit, e2e against local Supabase) on this branch and paste the results in the PR.
2. Propose, in a separate PR (no merge until CI runs again), a lower Actions consumption: do not re-run the full CI on main after a merge when the merged tree is identical to the PR head that passed; path filters so docs-only and apps/ios-only changes skip web e2e; keep concurrency cancel-in-progress; estimate minutes per PR before/after in the description.
Do not merge anything until CI is green again. Report in French.
