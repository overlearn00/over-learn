# ADR 0060 — Fondations iOS : identifiant de paquet, forme du projet, et les conversions que les tokens imposent

**Date :** 2026-11-29 · **Statut :** accepté · **Phase :** I1

## Contexte

La phase I0 a décidé l'organisation (`apps/ios` + paquet `OverlearnKit`,
[ADR 0045](0045-organisation-du-depot-pour-ios.md)), la cible
([ADR 0046](0046-version-minimale-ios-17.md)), les appareils
([ADR 0047](0047-iphone-et-ipad-des-la-v1.md)), le client
([ADR 0048](0048-supabase-swift-comme-client.md)), l'état
([ADR 0049](0049-observable-et-swift-concurrency.md)), les polices
([ADR 0052](0052-licences-des-polices-pour-l-embarquement.md)), les tests
([ADR 0053](0053-tests-ios-et-vecteurs-de-pluriels-partages.md)) et la
vérification ([ADR 0054](0054-ci-ios-job-filtre-puis-xcode-cloud.md)).

I1 écrit le premier Swift. En l'écrivant, six questions que les ADR de I0
laissaient ouvertes ont dû être tranchées — parce qu'un générateur ne peut pas
écrire « à décider » dans un fichier Swift. Elles sont ici, avec ce qu'elles
coûtent.

## Décision 1 — L'identifiant de paquet : `fr.overlearn.famille`

L'[ADR 0054](0054-ci-ios-job-filtre-puis-xcode-cloud.md) le renvoyait
explicitement à l'ADR de I1. Le voici, avec son raisonnement.

**`fr.overlearn.famille`**, et la cible de tests `fr.overlearn.famille.uitests`.

- **`fr.` et non `com.`** : le produit est français, s'adresse à des familles
  françaises, et la société d'Ibrahima est française. `com.` est l'habitude
  américaine ; `fr.` dit ce que le produit est. Les deux sont également valides
  pour Apple.
- **`overlearn` sans apostrophe ni tiret** : un identifiant de paquet n'accepte
  que des lettres, des chiffres, des points et des tirets. L'apostrophe
  d'« Over'learn » est donc impossible, et un tiret (`over-learn`) se retape
  mal au téléphone quand il faut dicter un identifiant au support d'Apple. Le
  nom affiché reste « Over'learn » (`CFBundleDisplayName`), qui est ce que la
  famille voit.
- **`.famille` et non `.app` ou rien** : le périmètre iOS est **l'application
  famille** (plan iOS, section SCOPE) ; l'administration reste web. Le jour où
  une application d'établissement ou un outil interne existerait, il prendrait
  `fr.overlearn.<autre>` sans qu'on ait à renommer celle-ci. `fr.overlearn.app`
  ne dirait rien, et `fr.overlearn` tout court interdirait tout voisin.
- **Un nom de domaine inversé qu'on possède** : la règle d'Apple veut un domaine
  dont on dispose. `overlearn.fr` est le domaine du produit ; si ce n'était pas
  (ou plus) le cas, **c'est cette ligne qu'il faudrait changer**, et c'est une
  question pour Ibrahima avant le premier téléversement.

**Pourquoi cela mérite une décision écrite** : un identifiant de paquet se
change très mal. Après le premier téléversement sur App Store Connect, il est
**définitif** — changer d'identifiant veut dire une nouvelle fiche, une nouvelle
application, et les utilisateurs de l'ancienne ne reçoivent plus de mise à jour.
Il est donc proposé maintenant, à froid, et non le jour de la soumission.

Il vit dans l'`xcconfig` (`OVERLEARN_BUNDLE_ID`), pas dans le projet Xcode :
une valeur qu'on relit dans un fichier de cinquante lignes plutôt que dans un
`project.pbxproj`.

## Décision 2 — Le projet Xcode est généré par XcodeGen, et committé quand même

`apps/ios/project.yml` est la **source** ; `apps/ios/Overlearn.xcodeproj` est
généré par `pnpm ios:project` (c'est-à-dire `xcodegen generate`).

**Pourquoi un générateur.** Un `project.pbxproj` écrit à la main est illisible
en revue (des identifiants hexadécimaux, aucune structure lisible), et deux
branches qui touchent au projet y produisent des conflits qu'on ne sait pas
relire. Un `project.yml` de cinquante lignes se relit — et c'est **là** que les
décisions des ADR de I0 sont visibles : `IPHONEOS_DEPLOYMENT_TARGET = 17.0`
(ADR 0046), `TARGETED_DEVICE_FAMILY = 1,2` (ADR 0047),
`SWIFT_STRICT_CONCURRENCY = complete` (ADR 0049).

**Pourquoi le `.xcodeproj` est committé malgré tout.** Pour qu'un double-clic
ouvre le projet sans rien installer. XcodeGen est un outil Homebrew ; exiger son
installation pour ouvrir le projet serait une barrière de plus entre Ibrahima et
son application.

**Le prix, et il est réel** : deux fichiers peuvent diverger. La règle est donc
écrite ici — **une structure de cible se change dans `project.yml`, puis on
régénère**, jamais l'inverse. Aucune barrière automatique ne le tient (il n'y a
pas de CI iOS, ADR 0054) : c'est la relecture de PR, comme pour la règle
« Fraunces pour les titres seulement ».

## Décision 3 — L'`xcconfig` : deux valeurs publiques, une clé vide, et le piège des deux barres

`apps/ios/Config/Overlearn.xcconfig` est **versionné**. Il porte :

| Clé                                   | Valeur                              |
| ------------------------------------- | ----------------------------------- |
| `OVERLEARN_SUPABASE_HOST` / `..._URL` | **à compléter** (projet de recette) |
| `OVERLEARN_SUPABASE_PUBLISHABLE_KEY`  | **à compléter**                     |
| `DEVELOPMENT_TEAM`                    | **vide** — question pour Ibrahima   |
| `OVERLEARN_BUNDLE_ID`                 | `fr.overlearn.famille`              |

L'[ADR 0045](0045-organisation-du-depot-pour-ios.md) disait « un `xcconfig` non
versionné, avec un `.xcconfig.example` ». **Cette ADR le corrige** : les deux
valeurs Supabase sont publiques par construction (la clé publiable est déjà dans
le navigateur de chaque visiteur, et ce n'est pas elle qui protège les données,
c'est la RLS), et le Team ID figure dans chaque application signée distribuée sur
l'App Store ([ADR 0054](0054-ci-ios-job-filtre-puis-xcode-cloud.md)). Deux
fichiers — un exemple et un vrai — pour des valeurs publiques, c'est une
divergence de plus à entretenir pour rien. Un `#include? "Local.xcconfig"`
(ignoré par git) permet quand même de garder une valeur hors du dépôt.

**Ce qui n'y entre jamais** : la clé secrète Supabase, les certificats `.p12`,
les clés App Store Connect `.p8`, les profils de provisionnement.

**Le piège des deux barres.** Dans un `xcconfig`, `//` ouvre un **commentaire** :
écrire `OVERLEARN_SUPABASE_URL = https://exemple.supabase.co` donne l'adresse
`https:`. On passe donc par une variable qui porte la barre
(`OVERLEARN_SLASH = /`). C'est le piège le plus connu du format, il ne se voit
qu'à l'exécution, et il est écrit en commentaire dans le fichier lui-même.

**Un remplacement par argument de lancement, en DEBUG seulement**, complète le
dispositif : `OverlearnConfig` lit d'abord `UserDefaults` (donc
`-OLSupabaseURL …` au lancement), puis l'`Info.plist`. Il sert à deux choses et
à rien d'autre : la suite XCUITest, qui doit pouvoir lancer l'application **sans
projet Supabase joignable**, et un essai contre une autre base sans toucher au
fichier.

La première version de ce lot le laissait actif dans **toutes** les
compilations, au motif que les deux valeurs sont publiques. Ce n'était pas la
bonne question. Le risque n'est pas la fuite d'un secret, c'est l'**orientation**
de l'application : un argument de lancement, ou une clé écrite dans les réglages
d'une application installée, suffisait à faire parler un paquet signé à une
autre base que la nôtre — et un parent y aurait saisi son adresse électronique
et son mot de passe. Le chemin est donc fermé par `#if DEBUG`. En Release, la
configuration ne peut venir que de l'`Info.plist`, donc de l'`xcconfig` compilé
dans le paquet. `OverlearnConfig.honoursEnvironmentOverrides` expose la
garantie pour qu'elle soit **vérifiable** plutôt que seulement écrite.

Et elle est vérifiée **en DEBUG**, ce qui n'allait pas de soi : un `#if` ne se
teste pas depuis la configuration qu'il exclut. `fromBundle` prend donc un
paramètre `honouringOverrides` dont la valeur par défaut **est** le drapeau de
compilation. Un appel ordinaire ne peut pas rouvrir la porte en Release, et la
suite peut jouer le comportement d'un Release sans se jouer en Release :
`ConfigTests` pose un remplacement dans les réglages, passe `false`, et exige la
valeur du paquet. Sans ce paramètre, la garantie n'aurait été affirmée que par
une exécution en configuration Release — donc jamais.

C'est aussi pourquoi `DEBUG` est posé explicitement par configuration dans
`project.yml` : XcodeGen le ferait par défaut pour une configuration de type
`debug`, mais une garantie de sécurité ne se repose pas sur un défaut d'outil.

## Décision 4 — Les polices embarquées sont les `.woff2` du web, et c'est un écart assumé à l'ADR 0052

L'[ADR 0052](0052-licences-des-polices-pour-l-embarquement.md), décision 2,
prévoyait d'embarquer les **`.ttf` / `.otf` amont non sous-ensemblés**. I1
embarque les **dix `.woff2` de `apps/web/app/fonts/`**, c'est-à-dire les fichiers
que le web sert déjà.

**Pourquoi.** Trois raisons, dans cet ordre :

1. **Les `.ttf` amont ne sont pas dans le dépôt**, et les télécharger n'est pas
   une décision de Claude : récupérer des fichiers chez Google Fonts ou sur
   GitHub est un geste qui appartient à Ibrahima.
2. **CoreText lit le WOFF2.** Ce n'était pas une supposition : le test
   `FontRegistryTests.coreTextReadsWoff2` ouvre chaque fichier et vérifie que
   CoreText y trouve le nom PostScript attendu. S'il cessait de le lire, la
   suite échouerait au lieu que l'application retombe silencieusement sur la
   police système.
3. **La question du nom réservé reste à l'amont.** Deux de nos quatre familles
   ont un nom de fonte réservé (« OpenDyslexic », « RevReading Lexend »), et une
   version modifiée ne peut pas le porter. Nous ne modifions rien : nous
   redistribuons le fichier **tel qu'il nous a été donné** par Google Fonts et
   Fontsource, exactement comme le web le sert. L'ADR 0052 avait déjà relevé ce
   point sans le trancher ; il reste à l'identique.

**Ce que l'écart coûte** : OpenDyslexic n'est distribué qu'en `latin` par
Fontsource, donc sans `latin-ext`. Les capitales accentuées et l'œ d'un texte
long en police OpenDyslexic retomberont sur une autre police. C'est acceptable —
c'est une police de **confort de lecture**, pas la police d'interface — mais
c'est à savoir, et c'est la raison de rouvrir la question avec Ibrahima.

**La licence a bien été vérifiée, et voici où** : les quatre textes de
`apps/web/app/fonts/licences/` (`Fraunces-OFL.txt`, `Lexend-OFL.txt`,
`AtkinsonHyperlegible-OFL.txt`, `OpenDyslexic-OFL.txt`), lus dans le dépôt. Les
quatre sont sous SIL OFL 1.1 et portent, mot pour mot, la clause qui autorise
l'embarquement : « The fonts, including any derivative works, can be bundled,
**embedded**, redistributed and/or sold with any software ». Le test
`licencesPresent` vérifie que les quatre textes sont bien dans le bundle livré,
parce que l'OFL l'exige (« each copy contains the above copyright notice and
this license ») et qu'une application livrée sans eux serait en infraction sans
que personne ne le voie.

**L'enregistrement est programmatique** (`CTFontManagerRegisterFontURLs`) et non
par `UIAppFonts` dans l'`Info.plist` : `UIAppFonts` attend des `.ttf` / `.otf` à
la racine du bundle de l'**application**, et nos fichiers sont des `.woff2` dans
le bundle du **paquet**.

## Décision 5 — Les conversions du générateur de tokens

Le générateur (`packages/design-tokens/scripts/native.mjs`) sort désormais les
**trois couches** : 80 couleurs semantic × 2 modes, 83 tokens semantic non
couleur, 114 tokens de composant. Les primitives ne sont **pas** exportées, et
c'est voulu ([ADR 0003](0003-design-tokens-trois-couches.md)).

Cinq conversions n'ont pas d'équivalent littéral entre le CSS et Swift. Aucune
n'invente une valeur ; chacune traduit celle de `tokens.json`.

1. **`rem` -> point, facteur 16.** Un `rem` vaut 16 px à la taille de texte par
   défaut ; un point iOS vaut la même chose à l'échelle 1. Le réglage de taille
   de texte du système (Dynamic Type) remplace le `--ol-text-scale` du web.
2. **`clamp(min, préférée, max)` -> la BORNE BASSE + un `Font.TextStyle`.** Les
   quatre tailles de titre du web sont fluides avec la largeur de la fenêtre ;
   sur mobile, ce n'est pas la largeur qui commande la taille du texte, c'est
   l'accessibilité. On exporte donc la taille **garantie** (celle du petit
   écran) et le style système dont elle suit la croissance. Prendre la borne
   haute donnerait un titre de 56 points sur un iPhone SE.
3. **`ch` -> point, facteur 8** (`68ch` -> 544 points). Aucune unité native ne
   compte en caractères. `1ch` est la largeur du zéro de la police ; pour Lexend
   à 16 points elle vaut très près de 8 points. Le facteur est écrit une fois,
   dans `CH_IN_POINTS`.
4. **Le flou CSS d'une ombre -> le rayon de SwiftUI, qui en vaut la moitié.** La
   conversion est portée par `OverLearnShadowLayer.radius`, et non recopiée dans
   une vue. Les couches gardent leur **token** de couleur et non sa valeur :
   une ombre doit changer avec le mode, comme sur le web.
5. **`120ms` -> `0.12`** : SwiftUI compte en secondes.

Deux choix de forme, qui sont des décisions et pas des détails :

- **Les familles de police sortent en noms LOGIQUES** (`OverLearnFontFamily.lexend`)
  et non en variables CSS (`var(--ol-font-lexend)`), qui n'ont aucun sens hors
  du navigateur. Le **nom PostScript** du fichier embarqué
  (« Lexend-SemiBold ») est écrit une seule fois dans `FontRegistry.swift` :
  il décrit le fichier, pas le token.
- **Une graisse porte son nombre ET sa forme SwiftUI**
  (`OverLearnFontWeight(numeric: 600, swiftUI: .semibold)`). Sans le nombre, il
  faudrait deviner à rebours ce que vaut un `Font.Weight` pour choisir le nom
  PostScript — et `Font.Weight` ne se lit pas.

Enfin, les **quatre points de rupture** sont exportés, bien qu'iOS range ses
écrans par classe de taille. Ils servent à retrouver les décisions du web (une
colonne latérale au-delà de 1024) et le fichier le dit : ils ne remplacent
jamais `horizontalSizeClass`.

**Ce que le générateur ne fait pas** : recalculer le contraste.
`check-contrast.mjs` le vérifie sur `tokens.json`, donc **une fois pour les
trois plateformes**.

## Décision 6 — Trois fichiers partagés, trois mécanismes différents, et une barrière pour les tenir

Le paquet Swift a besoin de fichiers qui vivent ailleurs dans le dépôt. Trois
cas, trois réponses, et la différence n'est pas une inconséquence :

| Fichier                          | Mécanisme                          | Pourquoi                                                                                                                                            |
| -------------------------------- | ---------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------- |
| `Tokens.swift`                   | **lien symbolique**                | C'est un fichier **source**, lu par le compilateur : un lien suffit, et il n'y a donc qu'un seul fichier à garder à jour (ADR 0045).                |
| `fallback.fr.json`               | **copie écrite par le générateur** | `pnpm i18n:pull` écrit les **deux** copies, et la CI vérifie la dérive des deux (`docs/ios/etat-des-generateurs.md`, §2).                           |
| Les dix polices, quatre licences | **copies**                         | **SwiftPM copie le lien symbolique au lieu de le suivre** : les ressources liées arrivaient dans le bundle en liens cassés — constaté, pas supposé. |

Et une barrière nouvelle, `pnpm ios:sync` (dans `pnpm verify`) : elle compare
les copies **octet pour octet** avec leur source, refuse un fichier embarqué que
le web ne sert pas, et vérifie que le lien des tokens pointe toujours au bon
endroit. Sans elle, une police mise à jour d'un seul côté donnerait deux rendus
du même produit, et personne ne le verrait avant une capture d'écran.

## Décision 7 — Les vecteurs partagés sont lus par `#filePath`, et non copiés

L'[ADR 0053](0053-tests-ios-et-vecteurs-de-pluriels-partages.md) voulait **un**
fichier lu par les deux suites. La suite Swift le lit donc par un chemin relatif
à `#filePath` (le fichier source du test), et non comme une ressource copiée
dans le paquet : une copie en ferait deux, donc deux vérités. `swift test`
tourne depuis le dépôt, où le chemin est toujours valide.

Les 23 cas d'ICU et les 14 cas de typographie sont **les mêmes objets** pour les
deux langages, et les deux suites échouent ensemble si l'une des deux
implémentations s'écarte.

## Conséquences

- `.gitignore` gagne les sorties Xcode (`xcuserdata`, `DerivedData`, `.build`),
  comme l'ADR 0045 le prévoyait.
- `.prettierignore` gagne `apps/ios/` : Prettier reformaterait le `project.yml`
  généré et les `.pbxproj`, et la CI échouerait sur des fichiers que personne
  n'édite.
- Aucune barrière « rien en dur » côté Swift n'existe (`check-no-hardcoded.mjs`
  ne lit que `.ts`, `.tsx`, `.css`, `.js`, `.mjs`, `.sql`). C'est donc la
  relecture qui tient la règle, comme l'ADR 0052 l'avait noté. **Candidat pour
  une barrière iOS** : un script qui refuse `Color(`, `.font(.system`, et un
  nombre nu dans un `padding` sous `apps/ios/Overlearn/`.
- Le Team ID et les deux valeurs Supabase manquent, donc **la connexion réelle
  n'a pas pu être essayée** dans cette phase. Les questions sont dans
  `TACHES.md`, pas devinées ici.
- Android reprendra les décisions 5 et 6 presque telles quelles : `Tokens.kt`
  reçoit déjà les mêmes couches, pour que la divergence casse à la génération
  et non six mois plus tard au premier écran Compose.
