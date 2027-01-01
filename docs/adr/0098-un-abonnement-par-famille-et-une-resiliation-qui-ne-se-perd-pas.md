# ADR 0098 — Un abonnement par famille, et une résiliation qui ne se perd pas

**Date :** 2027-01-01 · **Statut :** accepté
**Phase :** audit complet, lot paiement ([plan](../plan-audit-complet.md))
**Précise :** [ADR 0023](0023-stripe-prix-par-lookup-key.md), sur deux points dits plus bas

## Contexte

Un parent s'abonne par Stripe, sur le site. Trois clients lisent ensuite le même état,
et chacun peut supprimer le compte. Stripe et la base sont deux machines : rien ne les
met d'accord toutes seules. Cet ADR dit ce qui les tient ensemble.

Choix d'Ibrahima appliqués ici : supprimer le compte résilie tout de suite, et un seul
essai gratuit, celui de l'application.

Migrations : `20270101100000_one_subscription_per_family.sql` et
`20270101100100_ui_strings_subscription.sql`. Aucune ligne existante n'est effacée, et un
texte corrigé depuis l'administration est laissé tel quel.

## Décision

### Une ligne par contrat Stripe, une ligne par famille

`stripe_subscriptions` garde chaque contrat. `subscriptions`, que lisent les trois
clients, en est **déduite** : le contrat qui donne le plus de droits, puis le plus
récent. L'événement d'un ancien contrat met donc à jour sa propre ligne, jamais celle du
contrat en cours. Si deux contrats vivent malgré tout, l'accès tient et une alerte
s'affiche dans l'administration du site.

### Un ticket, plutôt qu'un verrou

Deux événements traités en même temps peuvent finir dans le désordre. Un verrou tenu
pendant un appel à Stripe bloquerait la base au rythme du réseau. On prend donc un numéro
**avant** de lire Stripe, et la base refuse une lecture dont le numéro est plus petit que
celui déjà écrit.

Pourquoi cela suffit : chaque changement envoie un événement, et son traitement prend son
numéro après le changement. Le plus grand numéro a donc toujours lu le dernier état.

### Ouvrir un paiement

Dans cet ordre, sous un bail de deux minutes pris en base :

1. fermer les sessions de paiement encore ouvertes ;
2. **ensuite seulement**, lister les contrats chez Stripe, qui fait foi ;
3. créer la session, valable une heure, sans essai Stripe ;
4. rendre le bail. S'il a été perdu, ou si le compte a disparu, la session est refermée.

Le client Stripe est créé avant le premier paiement : sans lui, on ne saurait pas quelles
sessions chercher.

### Supprimer un compte, d'où que ce soit

Les applications suppriment un compte par `delete_account`, sans passer par le site. La
demande de résiliation se pose donc **dans la base**, par un déclencheur, dans la même
transaction que l'effacement.

**On ne résilie que ce qu'une suppression faite dans cette base a inscrit.** Un compte
inconnu n'est pas un compte supprimé : il peut manquer à une sauvegarde restaurée, ou
appartenir à une autre base. Dans ce cas, l'événement rend 200, rien n'est annulé, et
l'équipe est prévenue. Règle générale : dans le doute, jamais d'annulation automatique.

La demande vise d'abord un contrat **précis**. Le client Stripe du compte effacé est inscrit
aussi, pour fermer ses paiements ouverts et reconnaître un contrat qui en naîtrait. Un
contrat posé par erreur sur le client d'une autre famille part donc seul.

La demande faite reste **90 jours** comme trace, réduite à un identifiant Stripe. Un
événement peut arriver tard : trois jours de rejeux automatiques, trente à la main, et
trois échéances mensuelles pour un contrat que tout le monde aurait manqué. Une demande
qui n'a pas abouti, elle, ne s'efface jamais.

La page publique de suppression dit cette durée, et pourquoi.

Elle est traitée aussitôt quand la suppression vient du site, sinon au prochain événement
de Stripe ou par `GET /api/stripe/rattrapage`. L'administration la voit après deux essais
manqués, ou après trois heures d'attente.

Un paiement abouti **après** la suppression est signalé « à rembourser », et son contrat
arrêté. C'est la date de la facture réglée, lue chez Stripe, qui le dit : ni l'état du
contrat ni son âge. On la relit une fois le contrat arrêté, puis à chaque événement, celui
d'une facture réglée compris. Une facture donne une seule alerte. Le
remboursement se fait à la main : rendre de l'argent est une décision, pas un automatisme.
L'administrateur ferme ensuite l'alerte, et le journal le garde.

Le compte est effacé d'abord, Stripe résilié ensuite : un code parental faux ne doit
jamais résilier un contrat, et une panne de Stripe ne doit jamais empêcher un parent
d'effacer ses données.

### Résilier

« Résilier votre contrat » agit directement, sans passer par le portail de Stripe : le
portail dépend d'un réglage fait ailleurs, et un réglage oublié laisserait un parent sans
sortie. Une période payée va à son terme ; un contrat impayé s'arrête tout de suite. Le
portail sert à la carte et aux factures.

Quand la réponse de Stripe se perd, l'écran ne prétend pas que rien n'a changé : on relit
Stripe. S'il ne répond toujours pas, l'écran dit que la demande n'est pas confirmée et
propose de vérifier.

Un parent peut revenir sur une résiliation programmée : « Garder mon abonnement ».

### L'état dit la vérité à toutes les versions

`access_state` rend l'état `canceled` et la vraie date de fin dès qu'une résiliation est
programmée. Les applications **déjà installées** savent afficher cet état : elles disent
vrai sans mise à jour. Formule, prix et prochain prélèvement sont des champs en plus, lus
par le site. Les applications ne montrent pas de prix (règle 3.1.1 d'Apple).

## Ce que cela précise de l'ADR 0023

- Le montant du contrat est **recopié** de Stripe pour être affiché. Il n'entre dans
  aucun calcul : Stripe reste seul à facturer.
- Le webhook n'est plus seul à écrire l'abonnement : le retour de paiement et la
  résiliation l'écrivent aussi, par la même fonction et avec un ticket. Le navigateur,
  lui, n'écrit toujours rien.

## Conséquences

- `plans.trial_days` reste en base et dans l'administration, mais n'est plus appliqué ; le
  champ le dit.
- `now()` apparaît dans la migration pour des durées techniques seulement : bail, reprise,
  date d'alerte. L'accès reste calculé sur `app_now`.
- L'adresse `/api/stripe/rattrapage` attend une tâche planifiée et `CRON_SECRET`. Tant
  qu'elle n'est pas branchée, un compte supprimé depuis une application n'est résilié
  qu'au prochain événement de Stripe ou à la prochaine suppression sur le site.
- L'adresse du webhook doit aussi recevoir `customer.subscription.paused`,
  `customer.subscription.resumed` et `invoice.paid`.
- Une base et un compte Stripe vont ensemble. Deux bases branchées sur le même compte
  Stripe recevraient les événements l'une de l'autre : rien ne serait résilié, mais chaque
  contrat de l'autre base ouvrirait une alerte.
- Le texte de suppression diffère entre le site, où la résiliation part aussitôt, et les
  applications, où elle est seulement demandée.

## Preuves

`supabase/tests/Y1_one_subscription.sql`, et `apps/web/e2e-webhook/abonnement.spec.ts` : le
vrai site, la vraie base, et un faux Stripe local qui garde un état. Le vrai Stripe n'a pas
été appelé.
