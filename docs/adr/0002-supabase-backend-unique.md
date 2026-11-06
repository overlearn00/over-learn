# ADR 0002 — Supabase comme backend unique, règles métier en Postgres

**Date** : 2026-11-06 · **Statut** : accepté

## Contexte

Les règles du produit (progression, séries de jours, badges, droits d'accès,
abonnement) devront s'appliquer à l'identique sur web, iOS et Android.

## Décision

Supabase (Postgres + Auth + Storage + Edge Functions), région EU. Les règles
métier vivent dans Postgres (fonctions, RLS, triggers) ou dans des Edge
Functions. Next.js ne porte que la présentation.

## Pourquoi

Une règle écrite dans Next.js ne s'applique qu'à un client sur trois. Écrite en
base, elle s'applique à tous, y compris aux appels directs à l'API.
La RLS a un avantage supplémentaire : elle protège même si le code applicatif
se trompe, puisque c'est Postgres qui refuse la ligne.

## Conséquences

- Chaque règle nouvelle se demande d'abord : « est-ce exprimable en SQL ? »
- Les migrations sont le livrable principal, pas le code web.
- Le typage TypeScript est **généré** depuis le schéma (`pnpm db:types`).
