# ADR 0005 — `app_now(parent_id)` au lieu de `now()`

**Date** : 2026-11-06 · **Statut** : accepté

## Contexte

Séries de jours, badges et expiration d'abonnement dépendent du temps. Les
tester en attendant sept jours n'est pas une option.

## Décision

`public.app_now(p_parent_id)` rend `now()` plus un décalage stocké dans
`app_time_offsets`, **uniquement** si le compte porte `is_test_account = true`.
Toute logique métier passe par cette fonction. `now()` reste autorisé pour les
horodatages techniques (`created_at default now()`).

## Pourquoi

Un point d'entrée unique rend le temps simulable sans toucher l'horloge système
ni dupliquer la logique par client. Deux barrières empêchent la dérive :
un trigger refuse un décalage sur un compte réel, et `app_now` ignore un
décalage résiduel si le compte n'est plus de test.

## Conséquences

- Un script (`pnpm guards`) refuse tout `now()` dans le SQL hors
  `default now()`, hors définition d'`app_now` et hors tests.
- Les tests pgTAP vérifient le décalage accepté, le décalage refusé et les bornes.
