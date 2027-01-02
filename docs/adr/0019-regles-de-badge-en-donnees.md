# ADR 0019 — Les règles de badge sont des données validées

**Date :** 2026-11-07 · **Statut :** accepté · **Phase :** 2b

> **Complété par l'[ADR 0101](0101-badges-et-series-comptent-des-questions.md).** Une règle
> compte des questions différentes, et non plus des essais.

## Contexte

Un badge se gagne sous condition : tant de bonnes réponses, tant de jours
d'affilée, tel taux de réussite. Écrite en code, chaque condition demande une
migration et un déploiement — à Aïda, qui gère le contenu et n'est pas
développeuse.

## Décision

La condition est une colonne `rule` en JSONB, validée à l'écriture par un
schéma JSON versionné (`badge-rule.v1`), et évaluée par une fonction SQL qui
aiguille sur `rule.type`.

Trois types pour l'instant : `correct_answers` (avec option « sans aide » et
filtre par matière), `streak_days`, `subject_mastery` (avec un plancher de
réponses obligatoire).

Le type est **fermé des deux côtés** : le schéma refuse un type inconnu à
l'écriture, et la fonction ne saurait pas l'évaluer. Ajouter un type demande
donc les deux. C'est voulu — un badge accepté en base mais jamais gagné serait
pire qu'un badge absent, parce que personne ne comprendrait pourquoi il ne
tombe jamais.

L'attribution appartient à la base : un trigger `after insert` sur `attempts`
appelle `award_badges`. Les clients n'ont aucun privilège d'écriture sur
`student_badges` et ne peuvent appeler ni l'attribution ni l'évaluation.

## Conséquences

- Ajouter un badge devient un `INSERT`. Changer un seuil, un `UPDATE`.
- Le trigger est `after` et par ligne : un badge manqué se rattrape à la
  tentative suivante, tandis qu'une réponse perdue ne se rattrape pas. La
  réponse prime toujours.
- `subject_mastery` impose un plancher de réponses : décerner une maîtrise sur
  deux questions réussies décrédibiliserait tous les autres badges.
- Les cinq badges livrés partent en **migration**, pas dans le seed : le seed
  ne va pas en production, et une base distante sans badge rendrait la fonction
  invisible.
