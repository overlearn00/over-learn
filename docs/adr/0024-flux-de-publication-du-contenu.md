# ADR 0024 — Le flux de publication du contenu vit dans la base

**Date :** 2026-11-07 · **Statut :** accepté · **Phase :** 3a

## Contexte

Les statuts `draft` / `review` / `published` / `archived` existaient depuis la
phase 0, et la RLS réservait déjà l'écriture du contenu à `admin` et `editor`.
Mais rien ne contrôlait ce qu'on faisait de ces statuts :

- `archived` → `published` passait, `draft` → `archived` aussi. Un statut qui
  accepte n'importe quel saut n'est pas un flux de travail, c'est une colonne
  de texte.
- On pouvait publier un exercice dont l'explication valait une espace. Le
  schéma JSON exige la clé, pas qu'elle dise quelque chose. Or le produit
  vérifie la compréhension : une bonne réponse sans explication n'apprend rien.
- On pouvait publier un exercice de compréhension dont le texte restait en
  brouillon. L'enfant aurait lu une question sur un texte invisible.
- Tout éditeur pouvait archiver, c'est-à-dire retirer un contenu du produit —
  un geste plus lourd que le corriger.

Aïda publiera seule, sans relecture par un développeur. Ces garde-fous ne
peuvent donc pas vivre dans l'écran.

## Décision

### La garde est un trigger, pas un écran

`content_status_guard()` s'exécute avant chaque insertion et chaque
modification de `texts`, `exercises`, `themes` et `badges`. Elle contrôle trois
choses, dans cet ordre : la transition est-elle légale, le rôle suffit-il, et
l'élément est-il complet.

Le web, iOS et Android partagent le même backend. Une règle écrite côté web ne
serait appliquée que sur un client sur trois.

Transitions permises :

```
draft    → review
draft    → published   (si la relecture n'est pas obligatoire)
review   → published | draft
published → draft | archived
archived → draft
```

**`published` → `draft` est volontairement ouvert.** Retirer tout de suite une
erreur vue en production est plus urgent que de respecter un sens de
circulation. En revanche `archived` → `published` est fermé : un contenu retiré
repasse par le brouillon, donc par une relecture.

Une modification de contenu **sans** changement de statut ne passe pas par la
garde : corriger une faute dans un exercice publié doit rester immédiat.

### Le motif de refus est une phrase, pas un booléen

`content_publish_blocker(entity, row)` rend la RAISON qui empêche de publier,
ou `NULL`. L'administration l'affiche **avant** le clic, en appelant
`content_publish_check(entity, id)` — la même fonction, sur la ligne en base.

Un écran qui calculerait ce motif lui-même finirait par annoncer « prêt à
publier » sur un élément que l'écriture refuse. Un refus découvert au clic est
un refus mal expliqué.

### Qui publie et qui archive sont des réglages

`content_publish_roles` (défaut `["admin", "editor"]`) et
`content_archive_roles` (défaut `["admin"]`), en `app_settings`. La validation
exige que `admin` figure dans les deux : une liste qui l'exclurait fermerait la
publication à tout le monde, y compris à celui qui pourrait la rouvrir.

`content_review_required` est **faux** par défaut. Aujourd'hui l'équipe
éditoriale, c'est Aïda : lui imposer de passer par `review` pour se relire
elle-même ajouterait un clic sans ajouter un relecteur. Le jour où quelqu'un la
rejoint, ce réglage passe à `true`.

### Restaurer ne touche pas au statut, et ne supprime rien

`restore_content_revision(entity_type, entity_id, revision)` réécrit le contenu
depuis l'instantané. Deux choix explicites :

- **le statut n'est pas restauré.** Revenir au contenu de la semaine dernière ne
  doit pas republier en silence un élément retiré depuis ;
- **rien n'est supprimé.** La restauration est une modification comme une
  autre, donc le trigger d'historique garde une photo de l'état d'avant : on
  peut défaire une restauration.

L'historique existait depuis la phase 0 sans moyen de s'en servir. Le voir sans
pouvoir y revenir ne sauve rien — ce qu'on veut, un lundi matin, c'est annuler
la modification de vendredi.

### Les révisions sont purgées

`purge_content_revisions()` garde `content_revisions_keep` versions par élément
(50 par défaut, entre 5 et 500), chaque nuit par `pg_cron`. Sans purge,
l'historique d'un exercice corrigé chaque semaine pendant cinq ans compte deux
cent cinquante lignes dont personne ne lira les deux cents premières.

## Conséquences

- Publier devient un geste séparé de la saisie. Le formulaire de création
  n'offre pas « créer et publier » : il ferait sauter la relecture sans le dire.
- Les codes `OL030` à `OL035` rejoignent la liste des erreurs traduites.
- Une contrainte de colonne peut masquer la garde : un titre fait d'espaces est
  refusé par `has_fr` à l'écriture, avant même d'arriver au contrôle de
  publication. Le contrôle le vérifie quand même, pour rester la dernière
  barrière si cette contrainte était un jour assouplie.
- La garde ignore le rôle quand `auth.uid()` est nul : les migrations et le
  seed livrent donc du contenu publié sans détour. C'est voulu — un contenu de
  référence n'a pas de rôle.
