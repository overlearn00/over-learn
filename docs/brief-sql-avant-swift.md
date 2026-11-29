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
