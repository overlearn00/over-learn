# ADR 0001 — Monorepo pnpm + Turborepo

**Date** : 2026-11-06 · **Statut** : accepté

## Contexte

Trois clients à venir (web, iOS, Android) et un backend unique. Les tokens de
design et les textes d'interface doivent être identiques sur les trois.

## Décision

Un seul dépôt, pnpm workspaces + Turborepo. `apps/web` consomme
`packages/design-tokens`, `packages/i18n`, `packages/db`, `packages/config`.

## Pourquoi

Avec trois dépôts, un changement de token devient trois pull requests et trois
versions en circulation. Ici, `tokens.json` change une fois et la CI vérifie que
toutes les sorties (CSS, Swift, Kotlin) sont régénérées.

## Conséquences

- Les paquets sont du TypeScript source, compilé par Next (`transpilePackages`).
- Les imports internes sont sans extension (`./locale`), parce que le bundler
  Next ne résout pas les suffixes `.js` sur des sources `.ts`.
- iOS et Android ne consommeront pas le TypeScript, mais liront les fichiers
  générés `Tokens.swift` / `Tokens.kt`, committés dans ce dépôt.
