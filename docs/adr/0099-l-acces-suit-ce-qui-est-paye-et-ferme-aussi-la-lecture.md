# ADR 0099 — L'accès suit ce qui est payé, et ferme aussi la lecture

**Date :** 2027-01-01 · **Statut :** accepté · **Phase :** audit, lot 3

Complète les ADR 0022 (le droit d'accès se calcule en base) et 0098 (un abonnement par
famille).

## Contexte

Ibrahima a tranché quatre points : un paiement refusé laisse sept jours, durée réglable ; à
l'expiration, la lecture se ferme comme les exercices ; les progrès de l'enfant restent ; un
remboursement total met fin à l'accès.

Stripe fait avancer la période d'un abonnement dès que la facture part, qu'elle soit réglée
ou non. Cette date dit ce qui est **facturé**. Le droit d'accès a besoin de ce qui est
**payé**.

## Décision

### Quand l'accès est ouvert

| État chez Stripe           | Ouvert jusqu'à                                     |
| -------------------------- | -------------------------------------------------- |
| actif, en essai            | la fin de la période, plus le délai                |
| paiement en retard         | la fin de la dernière période payée, plus le délai |
| résilié                    | la fin de la dernière période payée, sans délai    |
| impayé, suspendu, inachevé | fermé                                              |
| remboursé en entier        | fermé, essai du compte compris                     |

L'essai gratuit du compte reste dû à qui n'a pas été remboursé. Le délai est le réglage
`subscription_grace_days` : 7 jours, de 1 à 30. Il ne descend pas à zéro, parce qu'un
renouvellement met un moment à être confirmé.

La règle est écrite une fois, dans `subscription_opens_until`. `has_active_access` s'en sert
pour ouvrir, `access_state` pour dire la date : l'écran ne peut pas promettre autre chose que
ce que la base tient.

### D'où vient « payé »

Le site lit les **factures payées** de l'abonnement chez Stripe, et garde la fin de la
période qu'elles couvrent (`paid_until`). Il lit aussi si le dernier paiement a été rendu en
entier. Un remboursement partiel ne change rien à l'accès.

Un abonnement remboursé mais toujours en cours sera prélevé de nouveau. Le site ne résilie
pas de lui-même : l'administration reçoit une alerte. Si le parent résilie, le contrat
s'arrête tout de suite, puisqu'il ne reste aucune période payée.

### Ce que ferme un accès fermé

La base refuse, avec le code `OL020` déjà connu des trois clients :

- la fiche, les pages et la bibliothèque, et l'enregistrement d'une page lue ;
- les questions d'une série en cours ;
- la lecture directe des tables `exercises`, `texts` et `lessons`, qui ne rendent plus rien.

Restent ouverts : l'espace parent, les progrès, les badges, les séries terminées (avec les
seules questions auxquelles l'enfant a répondu), et la démonstration du site, qui ne lit pas
ces tables. L'équipe travaille sans abonnement.

`daily_exercise` et `resume_reading` répondent encore. Elles nomment une matière ou un titre,
jamais un contenu. L'accueil des applications installées charge ces lectures ensemble : un
refus y cacherait tout l'écran.

### Quand Stripe ne donne plus de nouvelles

Un événement peut se perdre. Deux réponses :

- **en base**, un abonnement actif dont l'échéance est passée ne reste ouvert que le temps du
  délai ;
- **`GET /api/stripe/rattrapage`** relit chez Stripe chaque contrat qui compte encore, une
  fois par jour, et plus tôt si son échéance est passée.

### Le réglage « bloqué » disparaît

`subscription_expiry_behavior` proposait « lecture seule » ou « bloqué ». Aucun client ne
lisait la différence. Le comportement est maintenant décidé et tenu par la base ; garder un
réglage sans effet tromperait celui qui le change. `access_state` rend toujours `read_only`,
la valeur que les applications installées savent décoder.

## Ce que voient les applications installées

Elles affichent déjà leur mur quand `access_state` dit l'accès fermé. Si l'accès se ferme
pendant qu'un écran est ouvert, le refus arrive sous un code qu'elles savent traduire. Aucune
mise à jour n'est nécessaire.

## Conséquences

- Les abonnements déjà en base gardent leur fin de période comme fin payée, sauf un paiement
  en retard, dont la période en cours est retirée. La tâche planifiée les relit en premier.
- L'adresse du webhook doit aussi recevoir `invoice.paid`, `invoice.payment_failed` et
  `charge.refunded`. Sans eux, la relecture quotidienne corrige, avec un jour de retard.
- Les images publiées restent lisibles par leur adresse pour un compte connecté : une
  illustration seule n'est pas une leçon.
- Un abonnement posé à la main, sans date, reste ouvert sans limite. Stripe en donne toujours
  une.

## Preuves

`supabase/tests/Y2_access_follows_payment.sql`, et la fin de
`apps/web/e2e-webhook/abonnement.spec.ts`. Le vrai Stripe n'a pas été appelé.
