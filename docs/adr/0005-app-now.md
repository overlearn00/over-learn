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

## Les exceptions, et ce qui les rend légitimes

**Ajouté le 2026-11-06 (audit de la phase 1).** Trois endroits utilisent
volontairement `now()`. Le critère est simple, et il tient en une question :
_est-ce que cette date appartient à la famille, ou au monde extérieur ?_

Une série de jours, un badge, une fin d'abonnement sont des faits **internes**
au compte : les simuler est une facilité de test sans conséquence. Une date
opposable à un tiers, ou produite par un tiers, n'appartient pas au compte —
la décaler ne simulerait rien, cela mentirait.

| Endroit                          | Pourquoi l'horloge réelle                                                                                                                                                                                                                            |
| -------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `publish_at` (textes, exercices) | Une publication éditoriale est **globale**. Suivre l'heure d'un compte ferait lire à un compte de test décalé un contenu non encore publié : une fuite, pas une facilité.                                                                            |
| `legal_documents.published_at`   | Même raison, et pire : un compte pourrait consentir à une version qui n'existe pas encore.                                                                                                                                                           |
| `consents.consented_at`          | Date **opposable** : elle fait foi devant la CNIL et fixe le départ de délais légaux. Elle n'appartient pas au compte.                                                                                                                               |
| `auth_login_age_seconds`         | L'horodatage comparé (`amr`) est écrit par le serveur d'authentification, sur l'horloge réelle. Comparer une heure réelle à une heure décalée ne mesure rien ; et un décalage négatif **élargirait** la fenêtre de sécurité au lieu de la resserrer. |

Chaque fichier concerné est listé nommément dans `scripts/check-no-hardcoded.mjs`,
avec sa raison en commentaire : l'exception reste explicite, et une nouvelle
demande son propre ajout à cette liste.

Conséquence pour les tests : ce qui se mesure sur l'horloge réelle ne se
simule plus en décalant un compte. Pour la fraîcheur d'une connexion, les tests
écrivent directement l'horodatage voulu dans `amr` — c'est plus direct, et
c'est fidèle à ce que fait le serveur d'authentification.

## Conséquences

- Un script (`pnpm guards`) refuse tout `now()` dans le SQL hors
  `default now()`, hors définition d'`app_now`, hors tests et hors la liste
  d'exceptions ci-dessus.
- Les tests pgTAP vérifient le décalage accepté, le décalage refusé et les bornes,
  et qu'une date de consentement **ne suit pas** l'heure simulée du compte.
