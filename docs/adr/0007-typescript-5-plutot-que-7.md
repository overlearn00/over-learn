# ADR 0007 — TypeScript 5.9 et non 7.0

**Date** : 2026-11-06 · **Statut** : accepté

## Contexte

TypeScript 7.0.2 (portage Go, beaucoup plus rapide) est publié. L'outillage de
lint ne l'accepte pas encore : `typescript-eslint@8.72.1` déclare
`"typescript": ">=4.8.4 <6.1.0"`.

## Décision

TypeScript **5.9.3** dans tout le monorepo.

## Pourquoi

Avec TS 7, `pnpm lint` ne tourne pas. Or le lint porte deux des règles non
négociables : aucun texte dans le JSX, aucune couleur en dur. Gagner quelques
secondes de compilation en perdant les barrières serait un mauvais échange.

## Conséquences

- À revoir quand `typescript-eslint` annoncera le support de TS 7.
- La version est épinglée à l'identique dans tous les `package.json`.
