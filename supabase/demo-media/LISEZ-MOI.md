# Illustrations de démonstration — provisoires

Ces fichiers sont **déposés dans le seau de stockage « media » par le workflow
de déploiement**, à chaque fusion dans `main`, avant que les migrations ne
soient appliquées. Ils ne sont utilisés par aucun code applicatif : seules les
fiches de `public.media` posées par la migration
`20261211030000_demo_illustrated_resources.sql` les désignent, par leur chemin.

## D'où ils viennent

De nulle part : ils sont **dessinés** par `scripts/illustrations-demo.mjs`, en
disques et rectangles arrondis, dans les couleurs de la charte v2 résolues
depuis `packages/design-tokens/tokens.json`. **Rien n'a été téléchargé** —
aucune banque d'images, aucun modèle génératif tiers, aucun dépôt. Une
illustration dont la licence n'est pas écrite dans ce dépôt n'entre pas dans une
application destinée à des enfants.

Les sources SVG lisibles sont dans `docs/design/illustrations-demo/`. Le seau
n'accepte que `image/jpeg`, `image/png` et `image/webp` : c'est le PNG qui part,
le SVG reste la source.

## Les régénérer

    node scripts/illustrations-demo.mjs

La barrière `node scripts/illustrations-demo.mjs --check` compare les SVG
versionnés aux tokens : si quelqu'un change une couleur de la charte sans
régénérer, elle échoue.

## Les retirer

Voir `docs/retrait/retrait-demo-illustree.sql`. Supprimer ce dossier ne suffit
pas : les objets déjà déposés restent dans le seau, et ne partent que depuis le
tableau de bord Supabase.
