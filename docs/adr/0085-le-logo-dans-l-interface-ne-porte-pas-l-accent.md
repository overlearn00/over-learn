# ADR 0085 — Le logo, dans l'interface, ne porte pas l'accent

- **Date** : 2026-12-10
- **Statut** : accepté
- **Lot** : O3 (« poser le logo sur le site »), brief dans
  [`docs/brief-o3-logo-sur-le-site.md`](../brief-o3-logo-sur-le-site.md)
- **Suite de** : [ADR 0078](0078-une-commande-qui-attend-ne-mesure-pas.md) pour la
  forme de la preuve, et du lot O1 (PR #98) pour le logo lui-même

## Le problème

Le 2026-12-10, Ibrahima a choisi « la bulle qui parle » : une bulle de parole
**corail**, les lettres « OL » en indigo profond.

Le projet dit, depuis la charte v2 d'Aïda : **un seul accent par écran, et le
corail habille le bouton qui fait avancer, et lui seul.**

Les deux ne tiennent pas ensemble. Une bulle corail dans l'en-tête d'une page
qui porte un bouton corail, c'est deux aplats de la même couleur aux deux coins
de l'écran — et le second est celui qui compte, celui qu'un enfant doit trouver
sans réfléchir.

Trois issues étaient ouvertes :

1. le symbole **monochrome** dans l'interface, le corail réservé au bouton ;
2. le symbole **en couleur là où il n'y a pas de geste à faire**, monochrome
   ailleurs ;
3. une **exception écrite** : le logo n'est pas un accent mais une signature.

## La décision

**Issue 1. Dans l'interface, le symbole est monochrome.** Il prend
`currentColor`, c'est-à-dire **l'encre du mot à côté de lui** — indigo sur le
papier, papier sur l'indigo —, et chacune de ces encres vient déjà d'un token.

**La bulle en couleur n'est pas perdue** : elle vit là où rien ne lui dispute
l'œil — favicon, icônes iOS et Android, documents, impression. Ces fichiers
étaient déjà en ligne avant ce lot, et ce lot n'y touche pas.

**Le symbole vit dans la coquille, pas dans le contenu.** L'en-tête du site
public et la barre du haut de l'application le portent. Ce qui se pose _à
l'intérieur_ d'un écran qu'une de ces coquilles habille déjà ne le reprend pas :
le pied de page du site public et le panneau de marque des écrans
d'authentification gardent le logotype seul. Une bulle par écran, toujours au
même endroit — en haut, au début.

## Pourquoi pas l'issue 2 (en couleur là où il n'y a pas de geste)

**Parce que les trois montages du verrou sont des coquilles PARTAGÉES, et
qu'une coquille ne sait pas quelle route elle rend.** Relevé au 2026-12-10, par
la barrière elle-même :

| Montage                                   | Routes servies |
| ----------------------------------------- | -------------- |
| `components/site-shell.tsx` (site public) | 3              |
| `components/top-bar.tsx` (application)    | 13             |
| `components/auth-panel.tsx` (connexion)   | 5              |

Rendre la bulle corail « quand l'écran n'a pas de bouton corail » voudrait dire,
concrètement, que la marque **change de couleur d'une page à l'autre à
l'intérieur du même en-tête**. Ce n'est pas une identité, c'est un défaut qui a
l'air exprès.

Et il faudrait, pour le calculer, qu'une règle de charte descende dans chaque
route — alors que ce projet tient précisément à ce que la logique ne vive pas
dans Next.js.

La porte n'est pas fermée pour autant : un écran qui serait **sa propre
coquille** et qui n'aurait **aucun bouton corail** peut se déclarer dans la
liste `BULLE_CORAIL_ADMISE` de `scripts/check-logo-accent.mjs`. Elle est vide
aujourd'hui, et c'est écrit comme une décision, pas comme un oubli.

## Pourquoi pas l'issue 3 (l'exception écrite)

**Deux raisons, et la seconde est mesurée.**

**La première.** « Une signature n'est pas un accent » ne se vérifie pas. « Un
seul corail par écran » se vérifie. Une règle qu'aucune commande ne peut
contredire finit par vouloir dire ce que chacun y lit. Et la bulle n'est pas un
filet de couleur : à la taille du verrou, elle couvre **plus de quatre cents
pixels carrés**, contre une vingtaine pour l'apostrophe corail du logotype —
vingt fois plus. Un glyphe coloré signe ; un aplat de la taille d'un bouton
concurrence.

**La seconde.** Mesurée avec l'outil du projet
(`packages/design-tokens/scripts/lib.mjs`, la fonction de `pnpm tokens:check`),
un symbole est un **objet graphique** au sens de WCAG 1.4.11 : seuil **3 : 1**.

| Ce que le symbole aurait porté       | Clair                 | Sombre    |
| ------------------------------------ | --------------------- | --------- |
| bulle corail sur l'en-tête (`card`)  | **2,99 : 1 — échoue** | 7,65 : 1  |
| bulle corail sur le papier (`page`)  | **2,79 : 1 — échoue** | 8,64 : 1  |
| **symbole monochrome, ce qu'on a**   |                       |           |
| encre du mot sur l'en-tête (`card`)  | **12,03 : 1**         | 8,50 : 1  |
| encre du mot sur le papier (`page`)  | 11,26 : 1             | 9,59 : 1  |
| encre claire sur l'indigo (`nav.bg`) | 11,26 : 1             | 14,62 : 1 |
| variante sur corail (non employée)   | 5,23 : 1              | 7,83 : 1  |

WCAG **exempte les logotypes** de toute exigence de contraste : la bulle corail
n'aurait donc rien violé. Mais elle aurait été, en clair, une marque **sous le
seuil** dans l'en-tête de chaque page du site — pas « non conforme », _molle_.
Le monochrome donne 12,03 : 1 au lieu de 2,99 : 1. Ce n'est pas un compromis
consenti à la règle de l'accent : c'est aussi le choix le plus lisible.

## Ce que la décision rend vérifiable

`scripts/check-logo-accent.mjs`, dans `pnpm guards`. Elle contrôle cinq choses,
et **chacune peut échouer** (ADR 0078 — une commande qui attend ne mesure pas) :

1. **l'encre du symbole n'est jamais le corail** — les règles `.ol-logo*` de
   `globals.css` sont résolues à travers les tokens, dans les deux modes, et
   comparées à `logo.bubble` ;
2. **aucun fichier de marque en couleur n'est importé par l'interface**
   (`logo.svg`, `icone.svg`…) — ils servent la favicon, pas les écrans ;
3. **le dessin n'est pas recopié** dans `apps/web` : le contour vient de
   `@over-learn/brand/web/marque`, généré, et recalculé par
   `scripts/check-logo-tokens.mjs` ;
4. **chaque absence de symbole est déclarée** avec sa raison, et chaque
   déclaration correspond à un montage réel ;
5. **les coquilles qui portent le verrou sont bien partagées** : le jour où
   l'une ne sert plus qu'une route, la raison écrite plus haut tombe, et la
   question « en couleur ici ? » doit être **reprise**, pas héritée.

Les quatre premiers contrôles ont été vus **rouges** avant d'être verts ; le
cinquième a été sondé en remontant son seuil, et il a bien compté 3, 13 et 5
routes.

## Ce que cette décision ne tranche pas

- **L'apostrophe corail du logotype** reste ce qu'elle était : le logotype de la
  charte v2, antérieur à ce lot. Elle n'est pas comptée comme un accent, et la
  barrière ne la juge pas. La raison est écrite au-dessus du contrôle 1.
- **La couleur de la tuile d'icône** (papier chaud ou fond foncé) reste ouverte
  et appartient à Aïda — voir `docs/design/logo.md`.
- **iOS et Android** n'ont pas été touchés. La même question s'y posera, et le
  relevé de ce document leur servira ; mais une décision prise sur des captures
  web ne vaut pas pour une barre de navigation Material ou un `NavigationStack`.
