# ADR 0006 — RLS deny par défaut, et tests qui tentent l'interdit

**Date** : 2026-11-06 · **Statut** : accepté

## Contexte

Données de mineurs. Un parent ne doit jamais voir l'enfant d'un autre. Une
politique RLS mal écrite ne produit aucune erreur : elle ouvre en silence.

## Décision

Deux verrous superposés :

1. **privilèges** : `revoke all ... from anon, authenticated`, puis des `grant`
   précis, y compris au niveau colonne (`grant update (display_name, locale) on
public.parents`) ;
2. **politiques RLS** sur chaque table, activées sans exception.

Les tests pgTAP **tentent** les accès interdits et vérifient l'échec.

## Pourquoi

Une table ajoutée plus tard sans politique est inaccessible, et non ouverte.
Les privilèges colonne empêchent un parent de se déclarer compte de test, donc
de s'offrir la simulation du temps.
Les tests sont la seule façon de constater qu'une politique protège vraiment.

## Conséquences

- Un test générique échoue si une table de `public` n'a pas la RLS activée.
- Un test générique échoue si une fonction `SECURITY DEFINER` ne fixe pas son
  `search_path`.
- `delete_account()` (RGPD) n'est appelable que par le parent ou un admin, et
  laisse une trace sans aucune donnée personnelle.
