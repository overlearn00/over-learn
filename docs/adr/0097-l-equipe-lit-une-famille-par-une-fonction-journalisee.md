# ADR 0097 — L'équipe lit une famille par une fonction journalisée

**Date :** 2027-01-01 · **Statut :** accepté
**Phase :** audit complet, lot sécurité ([plan](../plan-audit-complet.md))

## Contexte

Le journal doit pouvoir répondre à un parent : « qui a regardé le dossier de mon
enfant, et quand ? » (ADR 0028). Il ne le peut que si chaque lecture y passe.
[La note de décision](../decision-lectures-familles.md) proposait deux options ; Ibrahima
ayant demandé de corriger les constats de l'audit, c'est l'option A qui s'applique.

Migration : `20261231130000_family_reads_are_logged.sql`. Elle ne modifie et n'efface
aucune ligne. Preuves : `supabase/tests/X2_family_reads.sql`.

## Décision

**`find_family` est la seule lecture d'une famille réelle par l'équipe.** Elle demande le
rôle `support` ou `admin` et le second facteur, cherche par adresse exacte, rend l'état
du compte, et inscrit qui a regardé quel dossier. Un éditeur et un tuteur n'y ont pas
droit.

**Aucune table de famille ne porte de politique pour l'équipe** : ni `parents`,
`children` et `consents`, ni l'heure simulée, ni le compteur d'essais du code parental.
Ce dernier n'est lu par aucun client : il se ferme entièrement.

**Un membre de l'équipe qui est aussi parent garde sa famille**, avec les mêmes droits
qu'un autre parent.

**Deux lectures restent sans ligne au journal, et c'est voulu** :

- `children_count_by_level` rend des nombres, jamais une famille ;
- `test_families` et `test_child_view` ne montrent que des comptes de test. Un compte
  n'en devient un que dans les dix minutes qui suivent sa création, sans enfant ni
  consentement, et avec une adresse réservée.

**La règle se défend seule.** Le test lit le catalogue : une politique d'équipe sur une
table qui porte `parent_id` ou `child_id`, ou une fonction d'équipe nouvelle qui touche
aux familles, le fait tomber. L'ajouter à la liste est une décision, pas un oubli.

## Conséquences

- Aucun écran ne change, sur aucun des trois clients, applications déjà installées
  comprises : tous passaient déjà par ces fonctions.
- Un besoin nouveau de l'assistance demande une fonction, donc une migration.
- `children_for_device` et `child_for_device` gardent leur filtre sur le compte
  (ADR 0055) : deux barrières valent mieux qu'une.
- Les ADR 0055, 0059 et 0087 citent `children_select_staff`, qui n'existe plus. Leurs
  décisions ne changent pas.
