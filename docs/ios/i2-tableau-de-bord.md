# Le tableau de bord parent : ce que I2 a mesuré, et la décision qui reste à prendre

**Phase :** I2 · **Écrit le :** 2026-12-03 · **Décision demandée à :** Ibrahima
· **Rien n'a été écrit en SQL.**

## La question posée

Le brief de I2 demandait de traiter le « point dur iOS » de la liste d'enfants —
cinq appels par enfant sur mobile — en précisant : **si bien le corriger demande
une nouvelle fonction SQL, ne pas l'écrire ; noter le constat et s'arrêter pour
audit.** C'est le cas. Voici le constat.

Le relevé d'origine est
[`logique-a-deplacer.md` §S3](logique-a-deplacer.md) et
[`parite.md` → `/espace-parent`](parite.md). Il décrit la page web
`app/espace-parent/page.tsx` : par enfant, `child_metrics`, `child_streak`,
`listChildBadges`, `getLastActivity`, `getAvatarState` — la dernière faisant
elle-même trois lectures. Soit **huit allers-retours par enfant**, plus deux
lectures communes.

## Ce que I2 a réellement livré, et pourquoi la mesure n'a pas pu être faite

**L'écran de I2 ne fait aucune de ces lectures.** La liste d'enfants de l'espace
parent iOS lit **une** chose : `children_for_device()`, un appel pour toute la
famille, qui rend déjà le libellé du niveau par une jointure. L'abonnement lit
`access_state()`, un appel. Le code parental, `parent_pin_state()`, un appel.

Il n'y a donc, dans I2, **aucun écran à cinq appels par enfant**. Le tableau de
bord qui les ferait — progression, séries, badges, avatar, dernière activité —
est le périmètre de **I3 (progression)** et **I5 (badges et avatar)** : les
écrans n'existent pas encore, et les fonctions qu'ils appelleront non plus côté
iOS.

Conséquence directe, et c'est le point : **il n'y a rien à chronométrer.**
Mesurer `parent_overview()` contre l'écran actuel reviendrait à comparer un
appel à un appel. §S3 posait une condition explicite — « à ne faire que si I2
montre que c'est lent » — et I2 ne le montre pas, parce que I2 ne contient pas
l'écran en question.

## Ce que ça ne veut pas dire

Ça ne veut **pas** dire que §S3 est caduc. Le problème est réel et il arrivera :
il arrivera en **I3**, le jour où l'écran de progression par enfant sera écrit.
Le dire maintenant évite deux erreurs opposées :

- **écrire `parent_overview()` tout de suite**, sans chronomètre, sur une
  intuition — alors qu'une fonction d'agrégation en base est un contrat de plus
  à faire vivre pour trois clients, et que §S3 demandait précisément de ne pas
  la justifier par une intuition ;
- **cacher les résultats dans l'application iOS** quand I3 trouvera l'écran
  lent. C'est la tentation que §S3 nommait, et ce serait de la logique déplacée
  au mauvais endroit : un cache client qui décide ce qui est encore valable
  décide d'une règle.

## La décision à prendre, et quand

**Décision proposée : ne rien écrire maintenant ; rouvrir la question au début
de I3, chronomètre en main.** Concrètement, ce que I3 devra faire avant de
coder son écran :

1. Écrire l'écran de progression en appels directs, comme le web — un appel par
   source et par enfant.
2. Le mesurer sur un compte de démonstration à **trois enfants** (le cas qui
   fait mal), sur un réseau mobile bridé, pas en Wi-Fi de bureau.
3. Si le premier affichage dépasse ce qu'Ibrahima juge acceptable, **alors**
   ouvrir la PR F de §S3 (`parent_overview()`, `SECURITY INVOKER`, filtre
   `auth.uid()` dans le corps, tests pgTAP sur le cas du compte à la fois
   famille et équipe) — et faire appeler la même fonction par le web, pour que
   les trois clients partagent le contrat.

Si la mesure dit que c'est acceptable, la fonction ne s'écrit pas, et §S3 reste
ce qu'il est : un lot conditionnel non déclenché.

## Un point de sécurité à ne pas perdre en route

Le « point dur » de `parite.md` sur `/qui-joue` portait sur autre chose que la
vitesse, et celui-là **est** traité : le filtre `parent_id = auth.uid()` doit
être dans le corps de la lecture, et non laissé à la RLS, parce que
`children_select_staff` laisse un compte `admin` ou `support` lire tous les
enfants du produit — et qu'Ibrahima comme Aïda ont un compte à la fois famille
et équipe (audit de la PR 18, point 3).

iOS ne recopie pas ce filtre : il appelle `children_for_device()` et
`child_for_device(id)`, où le filtre est **dans la fonction SQL**
([migration 20261129100000](../../supabase/migrations/20261129100000_child_reads_and_guarded_deletions.sql)).
Trois clients, un seul endroit où ce filtre existe. Le jour où
`parent_overview()` s'écrira, elle devra tenir la même garantie — c'est déjà
écrit dans §S3, et c'est la première chose que son test pgTAP devra prouver.
