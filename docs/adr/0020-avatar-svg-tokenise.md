# ADR 0020 — L'avatar est du SVG tokenisé, débloqué par les badges

**Date :** 2026-11-07 · **Statut :** accepté · **Phase :** 2b

## Contexte

`children.avatar` stockait déjà les choix ; le catalogue manquait. Trois
options : attendre un illustrateur, générer des visuels, ou dessiner.

## Décision

Une pièce d'avatar est une **clé de forme**, dessinée en SVG à partir des
design tokens. Pas de fichier image.

- La charte graphique n'existe pas : inventer un style maintenant coûterait son
  remplacement complet.
- Une application destinée à des enfants n'affiche pas de visages générés.
- Le jour où un illustrateur livre, les dessins se branchent sur les mêmes clés
  par `media` : un changement de données, pas de code.

L'avatar est **sans visage** — ni yeux ni bouche. Trois traits mal placés font
une grimace, et prêter une émotion à l'élève n'est pas le rôle du produit.

Le déblocage est une donnée : `avatar_items.unlock_badge_code`, et un réglage
`avatar_unlock_mode` (`badge` par défaut, `free` ouvre tout). La vérification
vit en base, dans `set_child_avatar` : non par crainte d'un dégât, mais parce
qu'un badge qu'on contourne ne vaut plus rien.

Les pièces verrouillées sont **affichées**, désactivées, avec le badge qui les
ouvre. Une pièce cachée n'est pas un objectif, c'est une absence.

Teint et fond portent toujours une valeur ; cheveux, tenue et accessoire
peuvent rester vides. Un avatar sans teint est un trou, ne pas porter de
chapeau est une décision.

## Conséquences

- Le style est volontairement pauvre. C'est un remplacement, pas une identité.
- Ajouter une pièce demande une clé de forme côté client **et** une ligne en
  base. Le catalogue ne peut donc pas devancer le dessin, ce qui évite les
  pièces fantômes.
