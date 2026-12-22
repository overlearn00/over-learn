# ADR 0090 — Les visuels de vitrine sont engendrés depuis la marque, et mesurés par une barrière

- **Date** : 2026-12-22
- **Statut** : accepté
- **Lot** : A7 (« préparer le dépôt sur Google Play »), brief dans
  [`docs/brief-a7-fiche-play.md`](../brief-a7-fiche-play.md)
- **Suite de** : [ADR 0088](0088-l-icone-ios-est-une-copie-controlee-et-une-seule-taille.md),
  qui a posé l'icône iOS depuis le même paquet, et de
  [ADR 0086](0086-les-captures-android-ne-dependent-plus-d-une-machine-partagee.md),
  qui a déplacé les captures Android sur un runner
- **Voisin** : [ADR 0085](0085-le-logo-dans-l-interface-ne-porte-pas-l-accent.md),
  qui réserve le symbole monochrome à l'interface — une vitrine de magasin n'en
  est pas une

## Le problème

Google demande, pour publier une fiche, **deux images qu'aucun autre magasin ne
demande** : une icône de fiche en 512 × 512, et un **graphique de présentation**
en 1024 × 500 qui est obligatoire (« You must provide a feature graphic to
publish your store listing », page d'aide 9866151). Il demande en plus des
captures d'écran aux formats qui lui sont propres.

Aucune des trois n'existait. Et chacune pouvait être fabriquée de la façon la
plus simple et la plus mauvaise : ouvrir un éditeur d'images et la dessiner.

**Trois choses rendent ce chemin coûteux, et elles ne se voient pas tout de
suite.**

1. **Une image dessinée à la main sort de la charte le jour où la charte
   bouge.** C'est exactement le raisonnement qui a mis le logo dans un
   générateur (`packages/brand/scripts/build.mjs` : « un logo existe en neuf
   fichiers […] au neuvième, l'un des neuf serait oublié »). Une pièce de
   vitrine n'est pas moins exposée : elle est vue par plus de monde que
   l'application elle-même.

2. **Les exigences de format de Google se contredisent d'un fichier à
   l'autre.** L'icône de fiche veut un PNG **32 bits avec** canal alpha ; le
   graphique de présentation et les captures veulent du **24 bits sans**. Apple,
   sur son icône, exige l'inverse de Google sur la sienne. Personne ne retient
   cela, et l'erreur ne se voit pas à l'œil : les deux fichiers s'ouvrent et
   s'affichent pareil. Elle se découvre au téléversement, c'est-à-dire au pire
   moment.

3. **Nos captures sortent déjà au mauvais format, et rien ne le disait.**
   `adb exec-out screencap -p` rend du PNG **RGBA**. Les onze captures du lot A6
   dans le dépôt sont toutes en RGBA — mesuré. Elles auraient été refusées, une
   par une, sans que l'on comprenne pourquoi.

## La décision

**Les trois pièces sont engendrées, et une barrière les mesure.**

### 1. L'icône et le graphique viennent de `packages/brand`

Les deux sont écrits par `packages/brand/scripts/rendus.mjs`, dans
`generated/play/`, depuis la même géométrie et les mêmes tokens que l'icône de
lancement Android et que l'icône iOS. Ils sont **versionnés**, comme le reste
des rendus : un dépôt doit pouvoir montrer sa vitrine sans lancer Chromium.

Le graphique de présentation porte la tuile, le nom et une ligne, sur l'indigo
de la charte. La ligne vit dans une constante nommée `BASELINE` : c'est une
proposition, Aïda et Ibrahima la tranchent, et la changer est une ligne suivie
d'une commande.

**Conséquence acceptée** : `rendus.mjs` demande Chromium, donc il ne tourne pas
en CI (c'est déjà le cas, et c'est pourquoi la sortie est versionnée).

### 2. `avecCanalAlpha`, le miroir de ce qui existait déjà

Chromium rend du RVB dès qu'une page est entièrement opaque — notre tuile l'est
toujours. L'icône de fiche serait donc sortie en 24 bits, contre une exigence
écrite qui dit 32.

`packages/brand/scripts/png.mjs` savait déjà **retirer** un canal alpha
(`sansCanalAlpha`, écrit pour Apple qui le refuse). Il sait maintenant **en
ajouter un**, opaque partout. Les deux partagent le même défiltrage, extrait
pour l'occasion : deux boucles de défiltrage dans un même fichier, c'est une
seule qui se corrige et l'autre qui garde le défaut.

**Autre option écartée** : forcer Chromium à produire du RGBA en rendant un
pixel translucide. Cela aurait marché, et cela aurait fait d'une exigence de
format une bizarrerie du dessin — invisible, inexplicable, et impossible à
retrouver.

### 3. Les captures passent par la CI, sous un lot qui n'est pas un lot de recette

Le lot **`a7-store`** emprunte le parcours de `scripts/recette-android.sh` et
garde cinq écrans, portant **les noms de leurs jumelles d'iOS**
(`docs/screens/ios/i7-store/`). Deux fiches qui montrent des écrans différents
du même produit se repèrent alors à l'œil.

Le workflow retire le canal alpha avant de publier l'artefact
(`scripts/play-captures.mjs`), de sorte que les images descendent **prêtes à
téléverser** plutôt que prêtes à retoucher.

**Une capture reste en clair seulement : l'explication.** Changer de thème
recrée l'activité et la série reprend où la base dit qu'elle en est, c'est-à-dire
sur la question suivante — la jumelle sombre montrerait donc autre chose que son
nom. Le script disait déjà cela pour le lot A3b ; une vitrine peut encore moins
se le permettre.

Le parcours rend donc **neuf** images. **Google en accepte huit**, et c'est le
premier passage réel qui l'a montré — la barrière a refusé le dossier avant que
quiconque ne le découvre au téléversement. La jumelle sombre de « Qui joue ? »
est écartée : c'est l'écran le plus vide des cinq, donc celui dont le second
thème apprend le moins. Le détail est dans
[`docs/android/depot-play.md`](../android/depot-play.md) § 5.

**Et le dossier reçoit des images qui ne sont pas de la vitrine.** Le parcours
prend aussi des clichés d'échec, qui tombent dans le dossier du lot en cours
quel qu'il soit : ce passage en a déposé quatre, dont un nommé
`a7-store-echec-licence-atkinsonhyperlegible.png`. La barrière refuse désormais
toute image du dossier qui ne s'appelle pas `fiche-N`. **Le script de recette
n'est pas touché** : un cliché d'échec doit continuer d'être pris, c'est à cela
qu'il sert. Le garde est à l'entrée du dossier qui part chez Google, pas sur
l'outil de diagnostic.

### 4. Une barrière mesure, au lieu qu'on relise la page d'aide

`scripts/check-play-vitrine.mjs`, branchée dans `pnpm guards`, vérifie les
dimensions, le type de couleur et le poids des deux pièces engendrées, puis des
captures dès qu'elles sont dans le dépôt. Le dossier peut être **vide** sans
faute — les captures arrivent par une PR après un passage de CI, et une barrière
qui les exigerait tout de suite bloquerait le document qui explique comment les
prendre.

Elle échoue pour de vrai : les deux façons de la voir rouge sont écrites dans
son en-tête, et les deux ont été exécutées avant de l'accepter.

## Ce que cela coûte

- **Deux fichiers binaires de plus dans le dépôt** (26 Ko ensemble). C'est le
  prix déjà payé pour l'icône iOS et les favicons.
- **Une barrière de plus** dans `pnpm guards`, qui lit six fichiers au plus.
- **Un lot de captures qui n'est pas une recette.** `a7-store` apparaît dans la
  liste déroulante du workflow à côté de lots qui vérifient le produit, alors
  qu'il ne vérifie rien — il photographie. Le commentaire de la liste le dit, et
  c'est le seul remède honnête : le cacher aurait été pire.

## Ce qui n'est pas décidé ici

- **Le texte de la ligne du graphique de présentation** : proposition, dans
  `docs/fiches-magasins.md`.
- **Quels écrans valent une vitrine.** Les cinq retenus sont ceux d'iOS, par
  symétrie. Aïda peut vouloir d'autres écrans, ou un autre ordre : c'est un
  choix de produit, et il se fait en regardant les images.
- **La vidéo de présentation.** Google l'accepte et ne l'exige pas ; elle
  n'existe pas.
