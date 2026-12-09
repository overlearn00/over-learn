# Brief A10 — Android : l'écran de réglages de l'enfant

> **Ce brief est rédigé par Claude**, pas par Ibrahima. Il découle du relevé de
> parité `docs/android/parite-avec-ios.md` § 3, écrit par le lot A6. Aucune
> phrase de ce fichier n'est une consigne recopiée d'Ibrahima.

## Le manque

Sur iOS, l'enfant a un écran à lui : il choisit son thème, règle son confort de
lecture, et voit **une phrase d'exemple rendue avec ses réglages**.

Sur Android :

- le confort n'existe **que dans un texte**, pendant la lecture ;
- le thème n'existe **que dans l'espace parent**.

Donc **un enfant ne peut pas régler sa lecture avant de lire**. Il doit ouvrir
un texte, se débattre avec, puis régler. Pour un enfant dys, c'est exactement
l'ordre inverse de celui qu'il faudrait.

## Le périmètre

**Ce que tu possèdes** : `apps/android/app/src/main/kotlin/fr/overlearn/app/ui/enfant/`
— un écran nouveau, plus son entrée depuis `AccueilEnfantEcran.kt` et la
navigation de `ModeEnfant.kt`.

**Ce que tu ne touches pas** : la base (aucune migration), le web, iOS,
l'espace parent.

## La référence

`apps/ios/Overlearn/Child/ChildSettingsView.swift` — 79 lignes, à lire avant
d'écrire. Les quatre clés qu'il emploie **existent déjà en base** :

| clé                     | texte français                                                  |
| ----------------------- | --------------------------------------------------------------- |
| `child.settings.title`  | « Mon confort de lecture »                                       |
| `child.settings.intro`  | « Ces réglages te suivent partout : sur un texte, sur une leçon… » |
| `child.settings.theme`  | « Couleurs de l'écran »                                          |
| `child.settings.sample` | une phrase d'exemple, sur Lina et trente euros de courses         |
| `child.settings.menu`   | « Confort de lecture » — l'entrée depuis l'accueil                |

**Aucune migration, aucun texte nouveau.** Si tu crois manquer d'une clé,
écris-le dans la PR : c'est une décision d'Aïda, jamais une invention.

## Ce qui fait la valeur de cet écran : la phrase d'exemple

`child.settings.sample` n'est pas une décoration. C'est **le seul moyen pour un
enfant de voir ce qu'il règle**. Un curseur nommé « interligne » ne dit rien à
un enfant de CM1 ; une phrase qui s'écarte sous ses yeux, si.

Donc : la phrase d'exemple est rendue avec **exactement** le même moteur de
rendu que le texte réel — même police, mêmes tokens, même interligne, même
espacement des lettres. Si tu la rends autrement, elle ment, et un réglage
choisi sur un mensonge sera mauvais une fois dans le texte.

## Un écart connu, que tu n'as PAS à trancher

Le web propose **quatre choix nommés** pour la taille du texte — Petit, Moyen,
Grand, Très grand (`reading.size.small` / `.medium` / `.large` / `.xlarge`).
iOS affiche **deux boutons « A− » « A+ »**, sans dire où on en est.

Cet écart est ouvert **sur iOS aussi** (`docs/ios/parite.md`, « Écarts assumés,
qui restent », point 3) et il appartient à Aïda : afficher le cran en toutes
lettres à côté des boutons, ou passer à une liste nommée comme le web ?

**Ta consigne** : suis ce que fait iOS aujourd'hui — « A− / A+ » — pour ne pas
créer un troisième comportement. Et **écris dans ta PR** que l'écart reste
ouvert, en renvoyant à ce point. Si Aïda tranche plus tard, un seul lot
corrigera les deux clients au lieu de trois.

## Ce qui doit marcher à la fin

- Une entrée depuis l'accueil de l'enfant (`child.settings.menu`).
- Thème et confort réglables **avant** d'ouvrir un texte.
- La phrase d'exemple change **immédiatement** à chaque réglage.
- Les réglages **suivent l'enfant** : ouvrir ensuite un texte montre le même
  rendu. C'est ce que promet `child.settings.intro`, et une promesse de
  l'interface qui ne tient pas est un défaut.
- Rien n'est borné côté client : `set_reading_preferences` ramène une valeur
  hors liste. `LectureModels.kt` le dit déjà — « LES BORNES NE SONT PAS ICI. »

## Les règles du projet qui s'appliquent ici

- **Aucun texte d'interface dans le code.**
- **Aucune couleur en dur, aucun `px` arbitraire.** Un seul accent par écran.
- **Ni texte justifié, ni italique, ni capitales** — barrière `lisibilite-dys`.
  Texte courant ≥ 16 px, interligne 1,6 à 1,9, cibles ≥ 44 px, par les tokens.
- **Propriétés logiques uniquement** côté mise en page.
- **Fond de page gris chaud, jamais blanc pur.**

## La preuve attendue

Captures **en clair et en sombre** : l'écran au repos, la phrase d'exemple au
réglage le plus petit, au plus grand, et un texte ouvert ensuite **montrant le
même rendu**. Cette dernière paire est la preuve que les réglages suivent
vraiment — sans elle, le lot n'a montré qu'un écran joli.

Un test instrumenté qui règle, quitte, ouvre un texte et vérifie le rendu.

## Trois leçons de la soirée du 2026-12-09

1. **Une commande qui attend n'est pas une commande qui mesure** — ADR 0078.
2. **Un relevé de machine périme en minutes** quand la machine est partagée.
3. **Une barrière qui ne peut pas échouer ne prouve rien.**

## La machine

Mac de 16 Go partagé avec un autre projet qui compile du natif. **Sous 30 Go
libres (`df -h /System/Volumes/Data`), ne démarre pas.** Un seul émulateur à la
fois ; **lis le propriétaire** d'un appareil déjà démarré
(`lsof -a -p <pid> -d cwd`) plutôt que de le deviner, et ne tue jamais celui
d'un autre projet. À la fin : émulateur éteint, `./gradlew --stop`.

## Comment finir

Une PR, titre en anglais, portée courte. Le corps dit **ce qui est livré et ce
qui ne l'est pas, avec la raison**, et rappelle l'écart « A− / A+ » laissé
ouvert pour Aïda.
