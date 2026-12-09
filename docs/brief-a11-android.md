# Brief A11 — Android : les vides qui ne se nomment pas

> **Ce brief est rédigé par Claude**, pas par Ibrahima. Il découle du relevé de
> parité `docs/android/parite-avec-ios.md` § 3, écrit par le lot A6. Aucune
> phrase de ce fichier n'est une consigne recopiée d'Ibrahima.

## Le manque, et pourquoi ce n'est pas un détail

Six endroits où iOS dit quelque chose quand il n'y a rien à montrer, et où
Android laisse **un vide**. A6 l'a formulé mieux que moi :

> Ce n'est pas faux, mais c'est moins bon — **un vide qui ne se nomme pas
> laisse croire à un chargement sans fin**.

C'est vrai pour un adulte. Pour un enfant de CM1 devant un écran blanc, c'est
une application cassée. Et pour un parent qui vient d'ajouter son premier
enfant, c'est la première impression du produit.

## Les six clés, qui existent toutes en base

| clé                                 | texte français                                     | où                                  |
| ----------------------------------- | -------------------------------------------------- | ------------------------------------ |
| `badges.rail.none`                  | « Aucun badge publié pour l'instant. »              | le rail des badges, côté enfant      |
| `practice.done.badges`              | « Gagné pendant cette série »                       | la fin de série                      |
| `avatar.badge.earned`               | « Bravo ! Tu viens de gagner un badge. »            | l'écran avatar                       |
| `parent.overview.noChildren.title`  | « Aucun profil enfant pour l'instant »              | le tableau de bord parent            |
| `parent.overview.noActivity`        | « Pas encore de série. »                            | le tableau de bord parent            |
| `parent.overview.subject.none`      | « Pas encore commencé »                             | par matière, tableau de bord parent  |

**Aucune migration, aucun texte nouveau.** Il s'agit d'employer ce qui existe.

La clé `parent.overview.noChildren` (sans `.title`) existe aussi — « Ajoutez un
profil enfant pour voir quelque chose ici. » Regarde comment iOS les associe :
un titre et une phrase, pas l'un ou l'autre.

## Le périmètre

**Ce que tu possèdes** : `apps/android/app/src/main/kotlin/fr/overlearn/app/ui/enfant/`
(`BadgesEcran.kt`, `SerieEcran.kt`, `AvatarEcran.kt`) et
`.../ui/parent/` pour le tableau de bord.

**Ce que tu ne touches pas** : la base, le web, iOS.

**Attention au chevauchement** : les lots A8, A9 et A10 possèdent aussi des
fichiers de `ui/enfant/`. Si l'un d'eux tourne en même temps, écris-lui
directement, garde ton changement minimal, et attends-toi à rebaser.

## La distinction qui fait tout le lot

**Un vide n'est pas un chargement, et un chargement n'est pas une erreur.** Les
trois états doivent se distinguer à l'écran :

- **chargement** : un voyant, et rien d'autre ;
- **vide** : la phrase qui nomme le vide — « Pas encore de série. » ;
- **échec** : le message d'erreur, qui dit quoi faire.

Aujourd'hui, Android rend le vide **comme** le chargement : rien. C'est
précisément la confusion à supprimer. Et c'est aussi ce qui rend ce lot
testable : une bonne preuve montre les trois états côte à côte.

## Ce qui doit marcher à la fin

- Un compte parent **sans enfant** voit un titre et une phrase, pas une page
  blanche.
- Un enfant **sans badge** lit « Aucun badge publié pour l'instant. »
- Un enfant **qui n'a jamais commencé une matière** lit « Pas encore commencé »,
  pas un blanc ni un zéro.
- Une fin de série **sans badge gagné** ne montre pas un titre « Gagné pendant
  cette série » suivi de rien.

Ce dernier point est un piège classique : afficher l'en-tête d'une liste vide
est pire que de tout cacher.

## Les règles du projet qui s'appliquent ici

- **Aucun texte d'interface dans le code.**
- **Aucune couleur en dur, aucun `px` arbitraire.** Un vide se dit avec le texte
  secondaire des tokens, pas avec un gris choisi à la main.
- **Ni italique, ni capitales, ni texte justifié** — barrière `lisibilite-dys`.
  La tentation est réelle sur un texte de vide : ne l'écris pas en italique.
- **Aucune logique métier côté client** : « vide » se lit dans ce que la base
  rend, pas dans une heuristique.

## La preuve attendue

Captures **en clair et en sombre** des quatre cas, **et** de leur contrepartie
pleine — un compte avec enfants à côté d'un compte sans, un rail de badges
garni à côté d'un rail vide. Un vide ne se juge que contre son plein.

Le jeu d'essai demande un compte de démonstration sans enfant et un enfant sans
badge : prépare-les dans le parcours de recette plutôt qu'à la main, sinon la
preuve n'est pas rejouable.

Le parcours refuse déjà deux captures identiques à l'octet et compare le poids
des jumelles. Ici, **le piège est l'inverse de d'habitude** : deux captures de
vides différents peuvent légitimement beaucoup se ressembler. Vérifie ce que tu
captures par le contenu, pas seulement par le poids.

## Trois leçons de la soirée du 2026-12-09

1. **Une commande qui attend n'est pas une commande qui mesure** — ADR 0078.
2. **Un relevé de machine périme en minutes** quand la machine est partagée.
3. **Une barrière qui ne peut pas échouer ne prouve rien.**

## La machine

Mac de 16 Go partagé avec un autre projet qui compile du natif. **Sous 30 Go
libres (`df -h /System/Volumes/Data`), ne démarre pas.** Un seul émulateur à la
fois ; **lis le propriétaire** d'un appareil déjà démarré
(`lsof -a -p <pid> -d cwd`) au lieu de le deviner. À la fin : émulateur éteint,
`./gradlew --stop`.

## Comment finir

Une PR, titre en anglais, portée courte. Le corps dit **ce qui est livré et ce
qui ne l'est pas, avec la raison**.
