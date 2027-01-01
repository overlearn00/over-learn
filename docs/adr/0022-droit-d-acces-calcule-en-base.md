# ADR 0022 — Le droit d'accès se calcule en base, essai gratuit compris

**Date :** 2026-11-07 · **Statut :** accepté · **Phase :** 2c

> La règle elle-même est précisée par l'ADR 0099 : ce qui ouvre, ce qui ferme, et la fin du
> réglage `subscription_expiry_behavior`.

## Contexte

À partir de la phase 2c, le contenu est payant. Il faut donc répondre, à chaque
écran, à une question simple : **cet enfant peut-il travailler ?**

Deux endroits possibles pour la réponse : l'application web, ou Postgres.

## Décision

**Postgres.** `has_active_access(parent_id)` est la seule source de vérité, et
elle est appelée à l'intérieur de `start_attempt_session` et de
`record_attempt`, pas seulement par l'écran du paywall.

Le web, iOS et Android partagent ce backend. Une règle écrite côté web ne
serait appliquée que sur un client sur trois — et ce serait justement celui
qu'on peut modifier avec les outils de développement. Un écran qui se contente
de cacher un bouton ne cache rien : l'API REST de Supabase est publique.

### Trois façons d'avoir accès

1. **Un abonnement actif**, ou en période d'essai chez Stripe.
2. **Un abonnement résilié dont la période payée court encore.** Couper un
   service déjà payé serait du vol, quelle que soit la raison de la
   résiliation.
3. **L'essai gratuit du compte**, compté depuis sa création,
   `subscription_trial_days` jours (7 par défaut, 0 le coupe).

L'essai ne crée aucune ligne d'abonnement : il se déduit de la date de création
du compte. Créer un faux abonnement « essai » mélangerait deux choses
différentes et laisserait une ligne à nettoyer le jour où le vrai paiement
arrive.

### À l'expiration : `read_only`

`subscription_expiry_behavior` vaut `read_only` par défaut : les exercices se
ferment, la progression et les badges restent consultables. `blocked` ferme
tout.

Effacer de l'écran ce qu'un enfant a construit parce qu'un prélèvement a échoué
serait une punition, et elle tomberait sur la personne qui n'y peut rien.

## Conséquences

- Les tests pgTAP existants continuent de passer sans modification : les comptes
  qu'ils créent sont neufs, donc en période d'essai. C'est le comportement
  attendu, et c'est aussi ce qui montre que l'essai n'est pas une exception
  bricolée.
- Tout seuil est un réglage borné, éprouvé en le changeant : l'essai à zéro
  ferme bien l'accès d'un compte neuf.
- Un écran qui affiche le paywall le fait en lisant `access_state`, qui rend
  aussi de quoi l'expliquer — statut, fin de période, fin d'essai — pour que
  rien ne soit recalculé côté client.
