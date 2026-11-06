# ADR 0023 — Stripe : le prix par `lookup_key`, le webhook seul écrivain

**Date :** 2026-11-07 · **Statut :** accepté · **Phase :** 2c

## Contexte

L'abonnement passe par Stripe, en mode test pour cette phase. Trois questions :
où vit le prix, qui écrit en base, et que faire des rejeux.

## Décision

### Le prix vit chez Stripe, référencé par `lookup_key`

Aucun montant n'est stocké chez nous, et aucun identifiant `price_...` n'est
écrit dans le code. La base garde une clé — `subscription_price_lookup_key`
dans `app_settings` — et le serveur demande à Stripe quel tarif porte cette
clé.

Un montant stocké diverge un jour de ce qui est réellement prélevé, et ce jour-là
le client a raison contre nous. Un `price_...` en dur fige le tarif : changer de
prix demanderait un déploiement.

### Le webhook est le seul écrivain

`subscriptions` n'accorde aucune écriture cliente, même authentifiée. Un parent
qui pourrait écrire ici s'offrirait l'abonnement. Le webhook écrit avec la clé
de service, côté serveur, après **vérification de la signature** : sans elle,
n'importe qui connaissant l'URL s'accorderait un abonnement en envoyant un faux
événement.

La session de paiement est créée côté serveur : le navigateur ne voit ni la clé
secrète, ni le tarif, ni le montant. Il reçoit une URL.

### Les rejeux sont neutralisés

Stripe rejoue ses événements, parfois des heures plus tard. Un « abonnement
annulé » rejoué après une reprise fermerait l'accès d'un compte en règle. La
table `stripe_events` enregistre l'identifiant de chaque événement traité, et
sa clé primaire fait le travail même si deux livraisons arrivent en même temps.

### Stripe absent = fonction indisponible, pas panne

`STRIPE_SECRET_KEY` et `STRIPE_WEBHOOK_SECRET` sont **optionnelles**. Sans
elles, l'écran d'abonnement le dit et le reste de l'application tourne. Les
rendre obligatoires empêcherait de démarrer le projet en local et ferait
échouer la CI pour une fonction qui n'est pas encore branchée.

Une clé `sk_live_` est refusée au démarrage : cette phase est en mode test, et
se tromper de clé coûterait de vrais prélèvements sur de vraies cartes.

## Conséquences

- Changer de prix : créer un tarif dans Stripe avec la même `lookup_key`. Ni
  migration ni déploiement.
- Le webhook répond **503** quand Stripe n'est pas configuré, et non 200 : un
  200 ferait croire à Stripe que l'événement est traité, et il ne le renverrait
  jamais.
- La rétractation de 14 jours est **annoncée sur l'écran avant l'achat** et se
  traite par un remboursement depuis Stripe. Aucun bouton de remboursement
  n'est construit : il serait utilisé trois fois par an et porterait un risque
  disproportionné.
- Ce qui n'est pas vérifié tant que le compte Stripe de test n'existe pas : le
  paiement réel, la signature d'un vrai événement, et la forme exacte des
  objets renvoyés. Le reste — droit d'accès, paywall, idempotence, refus
  d'écriture — l'est.
