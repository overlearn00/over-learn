# ADR 0088 — L'icône iOS est une copie contrôlée, et une seule taille

- **Date** : 2026-12-10
- **Statut** : accepté
- **Lot** : O4 (« brancher l'icône d'application iOS »), brief dans
  [`docs/brief-o4-icone-ios.md`](../brief-o4-icone-ios.md)
- **Suite de** : le lot O1 (PR #98), qui a rendu l'icône, et du lot O2
  (PR #101), qui a corrigé le même défaut côté Android
- **Voisin** : [ADR 0067](0067-organisation-du-depot-pour-android.md) pour le choix
  lien / copie, [ADR 0051](0051-format-des-pieces-d-avatar-pour-le-natif.md)
  pour les icônes d'interface, qui ne sont pas celle-ci

## Le problème

Le lot du logo a rendu `packages/brand/generated/ios/AppIcon-1024.png` le
2026-12-10 depuis la charte v2 d'Aïda. **Rien ne la posait.** Le catalogue
`apps/ios/Overlearn/Assets.xcassets` ne contenait qu'un dossier `Icones/`
(les pictogrammes d'interface, ADR 0051), et `project.yml` portait
`ASSETCATALOG_COMPILER_APPICON_NAME: ''` — un réglage vide, assumé à l'époque
où le dessin n'existait pas encore.

L'application se serait donc installée avec un carré blanc, et personne ne
l'aurait vu : aucun test ne regarde une icône, et le harnais de la machine
refuse `xcodebuild`, donc aucune construction locale ne l'aurait montrée. C'est
exactement le trou d'Android, que `check-android-icone.mjs` a bouché.

Trois questions de structure se posaient, et aucune n'a de réponse évidente.

## La décision

**1. Une copie, pas un lien symbolique.** Le PNG est recopié à l'octet près
dans `Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png`, et une barrière
compare les deux empreintes SHA-256.

`actool` ne lit que les fichiers posés dans le jeu d'icônes, et un lien
symbolique dans un catalogue d'assets est précisément le genre de fragilité
qu'on ne découvre qu'à l'archivage — là où l'on ne peut plus rien vérifier ici,
faute de `xcodebuild`. L'ADR 0067 avait tranché l'inverse pour Android, où AAPT
suit le lien et où cela se vérifiait dans l'APK. Ici, la vérification ne serait
pas possible : donc une copie, et une barrière plutôt qu'une bonne intention.

**2. Une seule entrée 1024 en idiome `universal`.** Depuis Xcode 14, un jeu
d'icônes accepte un fichier unique et dérive lui-même les tailles. La vieille
grille de vingt PNG n'apporte rien et ajoute vingt occasions de dériver. La
preuve que la dérivation marche est dans la sortie d'`actool` : il écrit
`AppIcon60x60@2x.png` (iPhone) et `AppIcon76x76@2x~ipad.png` (iPad) à partir du
seul 1024, ce qui couvre les deux familles d'appareils que le projet cible
(`TARGETED_DEVICE_FAMILY: '1,2'`, ADR 0047).

**3. La preuve est `xcrun actool`, pas une construction.** `actool` compile le
catalogue seul et écrit un `Info.plist` partiel qui nomme l'icône reconnue. Le
plist obtenu porte `CFBundleIcons` → `CFBundleIconName = AppIcon`, pour iPhone
et pour iPad. Le même appel sur le catalogue d'avant donnait
`<dict/>` — vide — et l'erreur « None of the input catalogs contained a matching
[...] app icon set [...] named "AppIcon" ». Les deux sens ont été joués : une
preuve qu'on n'a pas vue manquer ne prouve rien.

## Ce que la décision rend vérifiable

`scripts/check-ios-icone.mjs`, dans `pnpm guards`, refuse quatre choses — et
chacune a été cassée exprès, une fois, pour voir la barrière tomber :

| Ce qui casse                                | Ce que ça donnerait sans barrière    |
| ------------------------------------------- | ------------------------------------ |
| la copie dérive de la source                | une icône périmée sur le téléphone   |
| le `Contents.json` ne nomme plus le fichier | un jeu d'icônes compilé vide         |
| `project.yml` perd le nom du jeu            | un carré blanc à l'installation      |
| le `project.pbxproj` n'est pas régénéré     | un dépôt juste, un projet Xcode faux |

La quatrième est la plus sournoise, et c'est pour elle que la barrière lit les
**deux** fichiers : `project.pbxproj` est engendré par `pnpm ios:project`, et un
`project.yml` corrigé sans régénération laisse un dépôt qui a l'air juste.

La barrière lit aussi l'en-tête du PNG : 1024 × 1024, et **pas de canal alpha**.
App Store Connect rejette une icône transparente après le téléversement, c'est-
à-dire après dix minutes d'attente, avec un courriel.

## Ce que cette décision ne tranche pas

Le **dessin** lui-même. Il vient de la charte v2 d'Aïda par
`packages/brand/scripts/rendus.mjs` ; ce lot n'y a pas touché et ne le pourrait
pas : une forme de marque se décide avec Aïda. Si l'icône doit changer, elle
change dans la charte, et la barrière exige alors la recopie.

Les **icônes alternatives** (`ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES`,
l'icône sombre et l'icône teintée d'iOS 18) ne sont pas posées. Elles demandent
d'autres dessins, donc une décision d'Aïda, et leur absence ne bloque aucun
envoi.
