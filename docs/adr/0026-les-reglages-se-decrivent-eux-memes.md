# ADR 0026 — Les réglages se décrivent eux-mêmes

**Date :** 2026-11-07 · **Statut :** accepté · **Phase :** 3b

## Contexte

`app_settings` porte les décisions produit depuis la phase 1 : limite
d'enfants, essais par question, heures calmes, durée d'essai gratuit. Les
bornes sont vérifiées par le trigger `app_settings_validate` — un entier entre
1 et 5, un pourcentage entre 50 et 95 — et ces bornes ne sont écrites qu'en
SQL.

Pour dessiner un écran de réglages, il fallait donc que le web sache que
`attempts_max_tries_per_item` est un entier entre 1 et 5. Deux options : le
recopier en TypeScript, ou le demander à la base.

Recopier crée une deuxième source de vérité. Le jour où une borne bouge,
l'écran refuse une valeur que la base accepte, ou propose une valeur qu'elle
refusera — et le message d'erreur sera « contrainte violée ».

## Décision

### Une colonne `editor`, livrée par migration

```json
{ "kind": "int", "min": 1, "max": 5, "group": "exercices" }
```

Cinq natures : `int`, `bool`, `enum` (avec `options`), `text`, `roles`. Plus un
drapeau `readonly` et un `group` pour l'ordre d'affichage.

L'écran lit cette colonne et dessine le champ qui convient. **Un réglage ajouté
par migration apparaît donc dans l'administration, avec ses bornes, sans qu'on
redéploie le web.**

### La description n'est pas modifiable par un client

`revoke update on app_settings from authenticated`, puis
`grant update (value, description)`. Un administrateur règle les **valeurs** ;
la description du champ suit le code.

L'ouvrir permettrait de s'inventer des bornes plus larges que celles du
trigger. L'écran accepterait la saisie, la base la refuserait, et la cause
serait introuvable.

> **Le piège, et il a été rencontré.** `revoke update (editor)` seul ne retire
> **rien** tant qu'un privilège `UPDATE` existe au niveau de la **table** : il
> couvre déjà toutes les colonnes, présentes et futures. Un test pgTAP l'a
> montré — il attendait un refus et n'en a pas eu. Il faut retirer le privilège
> de table, puis le redonner colonne par colonne.

### Les bornes affichées restent indicatives

L'écran affiche « Entre 1 et 12 » et n'empêche rien. La vérité est le trigger :
une valeur hors borne est **refusée**, pas tronquée, et le refus remonte
traduit. Un champ `min`/`max` HTML serait une politesse, jamais une garantie —
l'API REST est publique.

### `admin` est ajouté d'office aux listes de rôles

Pour un réglage de nature `roles`, le formulaire n'affiche pas de case
`admin` : la base exige sa présence dans chaque liste, et une case décochée par
mégarde fermerait un droit que plus personne ne pourrait rouvrir. L'action
l'ajoute quoi qu'il arrive, et l'écran dit pourquoi.

## Conséquences

- Ajouter un réglage demande trois choses dans la même migration : la clé dans
  la validation, sa valeur, et sa description `editor`. Oublier la troisième le
  rend invisible dans l'écran — un test pgTAP vérifie qu'aucun réglage n'est
  sans description.
- `subscription_price_lookup_key` est marquée `readonly`. Mal saisie, elle
  casse le paiement sans message clair, et elle se change en même temps qu'un
  geste dans Stripe — donc par quelqu'un qui est dans Stripe.
- L'écran des réglages est réservé à `admin`. Un éditeur corrige des textes ;
  il ne décide pas de la durée de conservation des réponses d'un enfant.
