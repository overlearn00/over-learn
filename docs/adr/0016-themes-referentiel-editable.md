# ADR 0016 — Les thèmes sont un référentiel éditable, pas une énumération

**Date :** 2026-11-06 · **Statut :** accepté · **Phase :** 2a

## Contexte

`texts.theme` était du texte libre. Trois conséquences : « vie quotidienne »,
« Vie quotidienne » et « vie-quotidienne » étaient trois thèmes différents ;
aucun écran ne pouvait proposer une liste fiable ; et une faute de frappe
créait un thème fantôme que personne ne retrouvait.

La liste réelle appartient à Aïda, qui n'est pas développeuse.

## Décision

Une table `themes` : `slug` stable en minuscules sans accent, libellé JSONB par
langue, description, ordre, `is_active`, `status`. `texts.theme_slug` la
référence.

Un texte porte **un** thème. Plusieurs auraient demandé une table de liaison,
donc un écran de sélection multiple, donc un choix éditorial que personne n'a
encore fait. Ajouter la table plus tard coûte une migration ; retirer un choix
qu'on a pris en coûte deux.

La liste semée est **provisoire** et marquée comme telle dans la migration.
La remplacer est un `UPDATE` depuis l'administration, jamais une migration.

## Conséquences

- Un thème retiré du catalogue (`is_active = false`) reste en base : les textes
  déjà publiés gardent leur rattachement, et rien ne casse rétroactivement.
- Les clients ne voient que les thèmes publiés **et** actifs : un thème en
  préparation n'apparaît pas dans un filtre côté enfant.
- La migration échoue si un texte existant porte un thème sans correspondance,
  plutôt que de laisser passer une donnée muette.
