# ADR 0021 — Notifications : dans l'application, bornées, à l'heure de la famille

**Date :** 2026-11-07 · **Statut :** accepté · **Phase :** 2b

## Contexte

Un badge gagné mérite d'être signalé au parent. Mais une application pour
enfants qui notifie sans retenue devient une application qui réclame de
l'attention, et c'est exactement ce que des parents reprochent aux écrans.

## Décision

**Dans l'application d'abord**, par courriel ensuite, jamais en notification
poussée. Une table `notifications` sert de boîte d'envoi ; le parent la
consulte quand il vient.

Deux garde-fous, tenus par la base et non par l'écran :

- **Heures calmes** : aucune notification n'est créée entre
  `notifications_quiet_hours_start` et `..._end` (21 h → 8 h par défaut).
- **Plafond hebdomadaire** : `notifications_max_per_week`, trois par défaut.
  Zéro est permis — il coupe les notifications sans rien désinstaller.

Les deux sont des réglages bornés, et des tests pgTAP les éprouvent en changeant
leur valeur.

### Les heures calmes sont évaluées dans le fuseau de la FAMILLE

Une colonne `timezone` sur `parents`, défaut `Europe/Paris`.

Évaluées sur l'horloge du serveur, « 21 h » tombe à 22 h une partie de l'année
et, pour une famille hors de France, à n'importe quelle heure. Le bug s'est
d'ailleurs manifesté dans les tests avant de se manifester chez quelqu'un : la
première version comparait une heure UTC, et le test échouait ou réussissait
selon l'heure à laquelle on le lançait.

## Conséquences

- Une notification perdue dans les heures calmes n'est pas différée, elle n'est
  pas créée. Rien ne justifie de réveiller une famille pour un badge.
- Le calcul passe par `app_now`, donc un compte de test peut rejouer une
  semaine en une minute — c'est ce que vérifient les tests du plafond.
- Les écrans affichent les garde-fous en toutes lettres : un parent qui ne
  reçoit rien un soir doit comprendre que c'est voulu, et non que la fonction
  est cassée.
