# ADR 0015 — Ce que mesure `attempts`, et ce qu'elle ne stocke pas

**Date :** 2026-11-06 · **Statut :** accepté · **Phase :** 2a

## Contexte

`attempts` est la table la plus lourde de conséquences du projet : séries,
badges, niveau de maîtrise et suivi parental s'en déduiront tous. Une erreur de
forme ici se paie en migrations sur des données d'enfants, donc en réécriture
de leur histoire.

Trois questions se posaient : **quelle granularité**, **ce qu'on calcule contre
ce qu'on stocke**, et **ce que le parent voit**.

## Décision

### Une ligne par réponse à une question

Pas une ligne par exercice. Un exercice de compréhension pourra porter
plusieurs questions, et un exercice répondu deux fois doit laisser deux traces :
c'est l'écart entre les deux essais qui dit quelque chose de l'apprentissage.
La clé est `(session, exercice, question, numéro d'essai)`.

### Rien de calculé n'est stocké

Aucun score, aucune série, aucun niveau de maîtrise en base. Tout se recalcule
en SQL depuis les tentatives.

Pourquoi : une valeur dérivée stockée se désynchronise le jour où la règle
change. Si les badges « sans aide » changent de définition, un score figé
devient faux pour tous les enfants, et il faudrait alors réécrire leur passé
pour que l'écran redevienne cohérent. Un recalcul coûte un peu de temps machine
et rend la règle modifiable sans migration.

### Le temps est mesuré, jamais montré à l'enfant

`client_elapsed_ms` est enregistré pour le suivi parental, et réglable par
`attempts_show_timer_to_child`, à **faux** par défaut. Un chronomètre visible
pousse à la vitesse et pénalise d'abord les élèves dys, que ce produit vise
explicitement.

Ce temps vient du navigateur, donc il n'est **pas fiable** : il sert au confort
de lecture du parent, jamais à accorder un badge ni à ouvrir un accès. Les
horodatages serveur font foi.

### Le parent voit des agrégats, pas chaque réponse

`attempts_parent_visibility` vaut **`aggregate`** par défaut. Le parent lit la
progression et les notions à revoir par `child_progress` ; la lecture ligne à
ligne reste fermée par la RLS.

Pourquoi ce n'est pas une politesse d'interface : un enfant qui sait chaque
réponse relue n'ose plus se tromper, et un exercice où l'on n'ose plus se
tromper n'apprend rien. Le réglage existe — une famille peut vouloir le
détail — mais il se change en base, pas dans un écran, et il est écrit.

### L'entretien est PROGRAMMÉ, pas seulement écrit

Deux tâches `pg_cron`, posées par migration :

| Tâche                        | Cadence             | Pourquoi cette cadence                                                                                                                  |
| ---------------------------- | ------------------- | --------------------------------------------------------------------------------------------------------------------------------------- |
| `close_abandoned_sessions()` | toutes les 15 min   | Le seuil d'abandon est en minutes ; passer toutes les heures laisserait une série « en cours » bien après que l'enfant a fermé l'écran. |
| `purge_attempt_details()`    | chaque nuit, 3 h 17 | Heure décalée volontairement : à 3 h 00 pile, toute l'infrastructure du monde se réveille en même temps.                                |

Ajouté après l'audit de la phase 2, qui a relevé que les deux fonctions
existaient, étaient testées, et n'étaient appelées par personne. Une durée de
conservation qu'aucune tâche n'applique n'est pas une politique de
conservation, c'est une intention — et l'écrire dans un ADR sans la brancher
aurait été pire que de ne rien écrire.

`pg_cron` tourne dans la base : rien à déployer ni à surveiller ailleurs. Un
test pgTAP vérifie que les deux tâches existent et sont actives.

### Les réponses brutes ne sont pas gardées indéfiniment

`purge_attempt_details()` efface `answer` et `client_elapsed_ms` au-delà de
`attempts_raw_retention_months` (12 par défaut). Ce qui reste : la notion
travaillée, la justesse, la date. Assez pour une progression, plus assez pour
reconstituer ce qu'un enfant a répondu un soir de novembre. C'est la
minimisation RGPD appliquée à un mineur, et c'est une fonction testée, pas une
intention.

### Aucune écriture cliente

Les clients n'ont **aucun** privilège d'écriture sur `attempts` ni sur
`attempt_sessions`. Tout passe par `start_attempt_session`, `record_attempt` et
`end_attempt_session`, qui vérifient la filiation, comptent les essais contre
le réglage et posent les dates sur `app_now`.

La justesse est tranchée **par la base**, à partir de l'exercice publié. Le
client envoie le choix coché, jamais « j'ai bon ». Sans cela, un navigateur
modifié s'accorderait tous les badges par l'API REST, qui est publique.

## Conséquences

- Les écrans de progression coûtent un calcul à chaque affichage. Si cela pèse
  un jour, on ajoutera une vue matérialisée — qui reste un cache, donc
  reconstructible, et non une vérité stockée.
- Un réglage changé s'applique immédiatement, y compris rétroactivement : une
  tentative passée reste ce qu'elle est, mais sa lecture change. C'est voulu.
- Les tests pgTAP ne vérifient pas les valeurs par défaut : ils en posent
  d'autres et vérifient que la règle suit. Un test du défaut ne prouve rien
  contre une constante écrite en dur.
