# Audit rétroactif du lot I4 — la lecture sur iOS (PR #62)

> Relu le **2026-12-10**, après coup. La PR #62 a été fusionnée le 2026-12-09
> avec **zéro revue et zéro commentaire** : une fusion n'est pas un audit, et
> c'est pour cela que ce fichier existe. Il juge le **diff fusionné**
> (`35adadc`, 40 fichiers, +3384) et dit, pour chaque défaut, s'il est **encore
> là aujourd'hui** — cinq lots sont passés sur ces fichiers depuis (I5, I6, I8,
> I9), et un défaut déjà refermé n'est pas une dette.

## Verdict

**I4 n'est pas conforme** : il est irréprochable là où il coûtait le plus cher —
**aucune règle métier n'est écrite en Swift**, et une règle qui l'aurait été a
été refusée et proposée en SQL — mais **trois défauts visibles par un enfant
subsistent aujourd'hui**, dont un bouton d'action qui porte un titre d'écran au
lieu de dire ce qu'il fait, et le mot à écouter qui n'existe pas pour un enfant
qui emploie VoiceOver.

## Comment ce verdict a été obtenu

Lu en entier, dans leur version fusionnée : `ChildGateway.swift`,
`ReadingModels.swift`, `ReadingStore.swift`, `ReadingWords.swift`,
`CoursesView.swift`, `ReadingView.swift`, `SpeechReader.swift`, les diffs de
`ParentFlowView`, `ParentStore`, `ChildHomeView`, `RootView`, `OverlearnApp`,
`TokenStyle`, les quatre fichiers de tests, `cles-dynamiques.json`,
`docs/recette-i4-ios-2026-12-09.md`, le § PR H de `logique-a-deplacer.md` et le
diff de `parite.md`. Comparé ligne à ligne avec le web correspondant
(`components/reading-screen.tsx`, `lib/reading.ts`,
`app/enfant/lire/[type]/[slug]/page.tsx`) et avec la migration
`20261129120000_set_reading_preferences.sql`. Deux captures d'I4 ouvertes et
regardées (`lecture-texte-light`, `lecture-derniere-page-light`).

**Aucun simulateur n'a été ouvert** : deux appareils d'un autre projet tournent
sur cette machine (`DIPTV.app`, `DIPTV_Phone`) et la consigne était de ne pas
les déranger. Tout ce qui demande un œil ou une oreille sur un appareil est
donc listé au § « Non vérifiable sans appareil », et non jugé.

---

## Les défauts, du plus coûteux au moins coûteux

### D1 — Le bouton de fin de lecture porte un **titre d'écran**, pas une action

`apps/ios/Overlearn/Child/ReadingView.swift:458` (fusionné : ligne 447)
— **encore présent aujourd'hui.**

Sur la dernière page, le seul bouton corail de l'écran affiche
`translator("courses.title")`, c'est-à-dire **« Cours »**. Le commentaire qui le
surplombe annonce pourtant « Retour aux cours », et le web met `common.back`
(« Retour ») au même endroit
(`apps/web/components/reading-screen.tsx`, bloc « l'action principale »).

Ce que cela coûte, concrètement :

- **pour l'enfant** : au bout d'un texte, le grand bouton corail — celui que la
  charte réserve à « ce qui fait avancer » — est étiqueté d'un nom de rubrique.
  Il ne dit ni qu'on sort, ni où l'on va. C'est visible dans la capture livrée
  avec la PR, `docs/screens/ios/i4/lecture-derniere-page-light.png` : un pavé
  corail qui dit « Cours » ;
- **pour Aïda** : `courses.title` sert déjà de titre à l'onglet
  (`CoursesView.swift:47`) et d'étiquette au bouton d'entrée sur l'accueil
  (`ChildHomeView.swift:364`). Elle ne peut donc pas renommer le bouton de fin
  de lecture sans renommer l'onglet, ni l'inverse — depuis l'administration,
  rien ne laisse deviner qu'une même clé tient trois choses différentes ;
- **pour la parité** : c'est un écart de clé entre le web et iOS sur le même
  contrôle, et il n'est écrit nulle part — ni dans `parite.md`, ni dans son
  § 6 bis.

Ce qu'il faudrait faire : employer `common.back` comme le web, ou demander à
Aïda une clé propre (par exemple `reading.back.to.courses`) et l'écrire en base
avant de l'employer — la barrière « clés iOS » refuse une clé qui n'existe pas
(§ Contrôles, prouvé).

### D2 — « Écouter » ment sur son état dès qu'on enchaîne deux lectures

`apps/ios/Overlearn/Child/SpeechReader.swift:76-99` et `:147-151`,
`apps/ios/Overlearn/Child/ReadingView.swift:213-226`
— **fichier inchangé depuis la fusion, donc encore présent aujourd'hui.**

`readPage` et `readWord` posent `speaking` **après** avoir appelé `stop()`. Or
`stop()` appelle `synthesiser.stopSpeaking(at: .immediate)`, qui fait appeler
`speechSynthesizer(_:didCancel:)` — lequel remet `speaking` et `spokenWord` à
`nil` **dans une tâche postée sur le fil principal**, donc **après** la ligne
qui vient de poser `.page` ou `.word`. La remise à zéro arrive en retard et
efface un état qui est, lui, à jour.

Le chemin qui fait mal, du point de vue de l'enfant :

1. il appuie sur « Écouter » : la voix lit la page, le bouton devient
   « Arrêter la lecture » ;
2. il touche un mot pour l'entendre : l'annulation de la page poste sa tâche,
   `speaking` passe à `.word`, puis la tâche en retard le remet à `nil` ;
3. le bouton redevient **« Écouter »** alors que la voix parle, et un appui
   dessus **relance la page depuis le début** au lieu de l'arrêter.

Autrement dit : après avoir touché un mot, l'enfant n'a plus de bouton pour
faire taire la voix — il en a un pour la faire recommencer. Les seules sorties
sont de tourner la page ou de quitter l'écran.

Ce qu'il faudrait faire : poser l'état **après** que l'annulation a été prise en
compte (ignorer un `didCancel` qui concerne une énonciation remplacée, par
exemple en comparant l'`AVSpeechUtterance` reçue à celle en cours), et une
épreuve qui enchaîne page → mot → page sur une doublure de synthétiseur.

### D3 — Les mots ne sont atteignables ni par VoiceOver ni au clavier, et l'écran dit quand même de les toucher

`apps/ios/Overlearn/Child/ReadingView.swift:292` (`.accessibilityElement(children: .combine)`),
`:317` (le mot est un `Button`), `:386` (la phrase « Touche un mot pour
l'écouter. ») — **encore présent aujourd'hui.**

Le panneau combine ses enfants en **un seul** élément d'accessibilité. C'est un
bon choix pour la lecture d'ensemble — sans lui, VoiceOver annoncerait cent
cinquante boutons avant d'atteindre « Page suivante » —, mais il a une
conséquence que le lot n'écrit pas : **les boutons-mots disparaissent** pour
VoiceOver et pour un clavier externe. « Toucher un mot pour l'écouter » devient
une fonction réservée au doigt d'un enfant qui voit.

Sur le web, ce n'est pas le cas : les mots sont des boutons parcourus au
**roving tabindex**, les flèches passent de l'un à l'autre, Entrée ou Espace lit
le mot choisi, et la base porte déjà la phrase qui l'explique
(`reading.words.help` : « Les flèches passent d'un mot à l'autre. Entrée ou
Espace lit le mot choisi. ») — clé **employée par personne sur iOS**.

`parite.md` présente pourtant le panneau combiné comme « l'équivalent iOS du
roving tabindex ». Les deux ne font pas la même chose : l'un regroupe, l'autre
distribue le focus. L'écart est réel, et il touche la règle du projet
« navigation clavier complète » et le public dys que l'écran sert.

Ce que cela coûte : un enfant qui emploie VoiceOver lit la page d'un bloc, mais
n'a aucun moyen de faire relire **un** mot — c'est-à-dire exactement le geste
que cet écran a été écrit pour offrir —, et il entend quand même l'invitation à
le faire.

Ce qu'il faudrait faire : soit rendre les mots atteignables par un autre canal
(rotor, action personnalisée d'accessibilité, ou un mode « mot à mot » qui
défait le regroupement), soit — si l'on garde le regroupement — ne pas montrer
l'invitation quand VoiceOver est actif, et écrire la décision dans `parite.md`.
La première est préférable : la seconde retire une fonction.

### D4 — Quand la relecture du profil échoue sans refus, l'enfant retombe sur l'écran que l'ADR 0076 voulait fermer

`apps/ios/OverlearnKit/Sources/OverlearnKit/Parent/ParentStore.swift:585-594`,
`apps/ios/Overlearn/Parent/ParentFlowView.swift` (`reprendreLeModeEnfant`)
— **encore présent aujourd'hui.**

La reprise est juste sur l'essentiel : elle part du marqueur du Trousseau, relit
le profil par `child_for_device(id)`, et **ne mène jamais à l'espace parent**.
Deux épreuves le tiennent (§ Contrôles).

Mais le repli d'un échec est **« Qui joue ? »**, c'est-à-dire précisément
l'écran que l'ADR 0076 décrit comme la fuite à fermer : « un enfant pouvait voir
les prénoms de ses frères et sœurs et jouer sous un autre profil ». Tant que
l'échec est un refus (`error.forbidden`, profil supprimé ailleurs) ou une panne
totale de réseau, la fuite ne s'ouvre pas : le sélecteur a besoin du même réseau
pour afficher quoi que ce soit. Elle s'ouvre dans l'entre-deux : une lecture de
profil qui échoue (délai dépassé, 503) pendant que la lecture de la liste
réussit. L'enfant voit alors la liste de la fratrie et peut jouer sous le prénom
d'un autre — sans code.

Ce qu'il faudrait faire : sur un échec **qui n'est pas un refus**, rester sur un
écran d'attente propre au mode enfant (« on réessaie », avec un bouton, comme I9
l'a posé ailleurs) plutôt que de redescendre au sélecteur ; et une épreuve qui
fait échouer `child_for_device` sans refus et vérifie qu'on n'atteint pas
« Qui joue ? ».

### D5 — Les bornes du confort sont recopiées en Swift, et rien ne tient la copie

`apps/ios/OverlearnKit/Sources/OverlearnKit/Child/ReadingModels.swift:203-213`
(`ReadingComfort`), `:153-175` (les défauts et les quatre crans),
`apps/ios/OverlearnKit/Tests/OverlearnKitTests/ReadingStoreTests.swift:547`
— **encore présent aujourd'hui.**

Les valeurs sont **justes aujourd'hui** : vérifiées une à une contre
`20261129120000_set_reading_preferences.sql` (taille 1→1,6 ; interligne
1,4→2,6 ; lettres 0→0,12 ; vitesse 0,5→1,4 ; défauts 1 / 1,8 / 0 / 1 / lexend)
et contre `READING_SIZES` du web (`[1, 1.15, 1.35, 1.6]`). La duplication est
assumée et documentée.

Ce qui manque, c'est la **barrière**. Le test qui s'en réclame —
« LES CRANS SONT CEUX DE LA FONCTION SQL » — compare `ReadingComfort` à
`ReadingComfort` : il échouerait si le code Swift cessait de borner, **jamais**
si la fonction SQL changeait de bornes. Aucun script de `pnpm guards` ne lit ces
quatre valeurs (vérifié : `grep ReadingComfort scripts/` ne rend rien).

Conséquence le jour où Aïda fait élargir une borne en base : l'enfant du web ira
jusqu'à la nouvelle valeur, celui d'iOS s'arrêtera à l'ancienne, et le bouton
« A+ » lui restera désactivé sans explication. Personne ne le verra avant une
capture.

Ce qu'il faudrait faire : une barrière qui lit les `least(greatest(...))` de la
migration la plus récente et les compare aux constantes Swift (et aux constantes
du web), sur le modèle de `check-ios-sync.mjs`.

### Trois points mineurs

- **D6** — `CoursesView.swift:177` et `ChildHomeView.swift:212` : le nom de la
  matière retombe sur une chaîne **vide** quand la liste des matières n'est pas
  là. La carte affiche alors « · Texte thématique » (clé `resource.meta`,
  « {subject} · {type} ») avec un point médian orphelin. Cela arrive si
  l'accueil a échoué à lire les matières puis que l'enfant ouvre « Cours ».
- **D7** — `ReadingWords.swift` + `WrappingRow` : chaque blanc est une vue à
  part, donc un blanc peut tomber **en début de ligne** et décaler le premier
  mot d'une espace. C'est visible dans la capture livrée avec la PR
  (`lecture-texte-light.png`, troisième ligne du second paragraphe : « plus
  longtemps. » est en retrait). Le web n'a pas ce point dur : le navigateur
  compose le texte lui-même.
- **D8** — `SpeechReader.swift` : aucune catégorie de session audio n'est
  posée (`AVAudioSession` n'apparaît nulle part dans `apps/ios`). Avec la
  catégorie par défaut, l'interrupteur « silence » d'un iPhone **coupe la
  voix** : l'enfant appuie sur « Écouter » et n'entend rien, alors que l'écran
  affiche « Arrêter la lecture ». Non vérifiable sans appareil, mais lisible
  dans le code — à regarder avec D2.

---

## Ce qui est vérifié, et bon

Dit ici pour que le prochain auditeur ne le refasse pas.

### Aucune règle métier en Swift — et une qui a été refusée

C'est le point le plus important du brief, et I4 le tient :

- `child_library` rend la liste, **son ordre**, l'avancement (`pages_read`,
  `pages_total`, `last_page`, `completed`) ; rien n'est recompté sur l'appareil
  (`ChildGateway.swift:806` — ligne 423 dans la version fusionnée —, `ReadingModels.swift:37-80`) ;
- les **filtres repartent en arguments** (`p_resource_type`, `p_subject_code`) :
  changer de pastille relit la base, l'appareil ne garde pas une liste entière
  pour en cacher la moitié (`ReadingStore.swift:214`, ligne 124 dans la version fusionnée) ;
- le **découpage en pages** vient de `resource_pages` — ce qui est la bonne
  décision, puisque le numéro de page est enregistré et doit désigner le même
  passage sur les trois clients ;
- la **reprise** est `last_page`, rendu par la base, jamais un numéro gardé sur
  l'appareil ;
- les **bornes** du confort sont tenues par `set_reading_preferences` ; le
  client ne refuse rien, il propose (réserve : D5) ;
- le **niveau scolaire** n'est jamais annoncé par le client, et le droit d'accès
  vient de `access_state` via `ChildStore` ; l'enfant voit le mur, jamais un
  prix (`CoursesView.swift:65-66`) ;
- **la règle qui manquait a été signalée, pas écrite.** L'illustration d'une
  ressource demande la fenêtre de publication et la jointure `media` que le web
  pose en TypeScript ; I4 a refusé de les recopier en Swift, a livré l'écran
  **sans illustration**, l'a écrit dans son rapport et dans `parite.md`, et a
  proposé la migration (« PR H » de `docs/ios/logique-a-deplacer.md`). C'est
  exactement la conduite que `CLAUDE.md` demande — et la suite lui a donné
  raison : le lot H puis I8 ont fait descendre la jointure en base et affiché
  l'illustration.

Scan complémentaire : aucune ligne Swift ajoutée par I4 ne contient de filtre de
publication, de tri métier, de calcul de série, de badge, de prix ni d'appel à
une horloge locale.

### Les textes

- Aucun texte d'interface en dur dans les fichiers du lot : tout passe par
  `translator(...)`, y compris « A− » et « A+ » (`reading.size.smaller` /
  `.bigger`) et la phrase composée « Français · Texte thématique », qui est une
  clé à paramètres (`resource.meta`) et non une concaténation.
- Les deux clés **fabriquées** du lot sont déclarées avec leurs valeurs
  possibles dans `apps/ios/cles-dynamiques.json` : `resource.type.<type>` et
  `lesson.kind.<kind>` — donc la barrière les contrôle au lieu de les ignorer.
- Aucune clé brute ne peut sortir à l'écran : toutes les clés littérales du lot
  existent dans `packages/i18n/fallback.fr.json` (vérifié par la barrière, et
  la barrière est prouvée plus bas). `error.notFound`, posée par
  `ReadingStore.swift:249` (ligne 150 dans la version fusionnée), y est également.
- Les champs traduisibles retombent sur le **français**, jamais sur la clé :
  `pickTranslation` (`ReadingModels.swift:224`), et une entrée sans titre
  disparaît de la liste au lieu d'ouvrir une ligne vide.

### Le style

- Barrières « rien en dur » relancées et **prouvées** (voir § Contrôles) :
  aucune couleur, taille, espacement ou propriété physique en dur, aucune règle
  dys enfreinte, dans les 539 fichiers contrôlés — fichiers Swift compris.
- Le confort de l'enfant **multiplie** un token de typographie
  (`TokenStyle.swift`, `scaled(by:)`) au lieu d'écrire des points : Dynamic Type
  continue d'agir par-dessus.
- Un seul accent par écran : le corail n'habille que l'action qui fait avancer
  (« Page suivante », puis la sortie sur la dernière page) ; « Écouter », A−,
  A+, « Police dys » et « Page précédente » sont au contour. Vérifié sur les
  deux captures ouvertes, fond papier chaud et non blanc.

### Le mode enfant

- La porte annoncée est **réellement fermée** : au lancement, le mode enfant
  reprend sur le marqueur du Trousseau et le profil est **relu** par
  `child_for_device(id)` ; seul l'identifiant est stocké — ni prénom ni niveau,
  la même ligne que le cookie du web.
- Un échec de relecture ne mène **jamais** à l'espace parent (réserve D4 sur le
  repli choisi).
- Un refus de la base efface le marqueur : j'ai vérifié que la branche
  `errorKey == "error.forbidden"` est bien celle qui se produit — `selectChild`
  pose cette clé quand `child_for_device` rend `null`, c'est-à-dire le cas d'un
  profil supprimé ailleurs (`ParentStore.swift`, `selectChild`), et
  `OverlearnErrorKeys.database` la pose aussi pour `42501` et `PGRST116`. Ce
  n'est donc pas une branche morte.
- `CoursesView` n'ouvre aucune porte vers un écran de parent : son seul bouton
  de sortie revient à l'accueil de l'enfant, et la passerelle de l'enfant n'a
  pas de méthode qui sache demander l'état du compte.
- Le contenu non publié n'est pas atteignable : tous les filtres sont en base,
  et une ressource sans page est refusée au lieu d'ouvrir un écran vide.

### Les deux types de ressource

Un seul écran, et la leçon **n'est pas un cas dégradé** du texte :

- `ReadingView` ne connaît pas le type, sauf pour afficher une étiquette ;
- la section d'une leçon (`notion`, `exemple`, `astuce`) est rendue par la base
  dans `ResourcePage.kind` et affichée comme une pastille nommée par
  `lesson.kind.<kind>` ; un texte rend `nil` et **aucun nom de remplacement
  n'est fabriqué** ;
- un `heading` vide ne laisse pas de titre vide ;
- l'identité d'une entrée est `type:id`, donc un texte et une leçon qui
  porteraient le même identifiant dans deux tables ne se confondent pas ;
- les captures montrent les deux (`lecture-texte-*`, `lecture-lecon-*`), et le
  filtre « Leçons » a sa propre capture.

### La vie privée

Rien de neuf n'est stocké sur l'appareil : le confort de lecture vit sur le
profil **en base**, le Trousseau ne gagne aucune entrée, aucun fichier audio
n'est produit ni envoyé (`AVSpeechSynthesizer` parle localement), et le jeu de
démonstration est fictif et **enfermé dans `#if DEBUG`** (`TestBackend.swift`,
contrôlé par la barrière « connexion automatique de recette »).

---

## Non vérifiable sans appareil — écran par écran

Rien de ce qui suit n'a été jugé. Aucun simulateur n'a été ouvert (deux
appareils d'un autre projet tournent sur cette machine). Liste destinée au
prochain lot qui en aura un.

**Écran « Cours » (`CoursesView`)**

- que les pastilles de filtre passent correctement à la ligne en Dynamic Type
  XXL (la mise en page `WrappingRow` est faite main) ;
- que la pastille choisie se distingue à l'œil, et pas seulement par le trait
  d'accessibilité ;
- l'ordre de parcours de VoiceOver entre les deux rangées de filtres et la
  liste ;
- le cas D6 : une carte affichée alors que les matières n'ont pas été lues.

**Écran de lecture (`ReadingView`), texte et leçon**

- **la voix** : qu'« Écouter » lise bien la page, dans une voix française, à la
  vitesse réglée — et le comportement de D2 (page → mot → page) ;
- **le surlignage** du mot prononcé, et qu'il suive la voix sans décalage sur
  une page entière (le découpage est compté en UTF-16, ce qui est le bon choix,
  mais seule une écoute le prouve) ;
- que l'interrupteur « silence » de l'iPhone coupe ou non la voix (D8) ;
- VoiceOver sur le panneau combiné : ce qu'il annonce réellement, et D3 — qu'un
  mot n'est pas atteignable ;
- un clavier externe : ce qui est atteignable, et dans quel ordre ;
- le retrait d'une espace en début de ligne (D7) sur d'autres textes qu'« Au
  marché » ;
- le rendu de la police OpenDyslexic sur une page longue (la réserve de chasse
  déjà écrite dans la recette d'I4).

**Reprise du mode enfant**

- que les trois drapeaux du **Trousseau** survivent réellement à la mort du
  processus : les épreuves emploient `InMemoryDeviceFlagStorage`, donc elles
  prouvent la **logique**, pas la persistance. La recette d'I4 l'a joué à la
  main sur simulateur (`simctl terminate`, puis réinstallation) et l'a noté
  conforme — c'est aujourd'hui la seule preuve de ce point, et elle n'est pas
  rejouable automatiquement.

---

## Les contrôles relancés, et ce que chacun refuse

| Contrôle                           | Résultat                                                   | Ce qu'il prouve                                                                        |
| ---------------------------------- | ---------------------------------------------------------- | -------------------------------------------------------------------------------------- |
| `pnpm guards`                      | **vert** (sortie 0), 7 barrières                           | voir les deux lignes ci-dessous pour ce que deux d'entre elles refusent **réellement** |
| `pnpm lint --force`                | **vert**, 6 tâches, 0 en cache                             | relancé sans cache : un « vert » venu du cache de Turbo n'aurait rien prouvé           |
| `pnpm typecheck --force`           | **vert**, 6 tâches, 0 en cache                             | idem                                                                                   |
| `pnpm ios:test` (`swift test`)     | **vert**, **345 épreuves, 33 suites** (271 au moment d'I4) | tourne **sans simulateur** : c'est le paquet `OverlearnKit` seul                       |
| Épreuves XCUITest (captures, a11y) | **non relancées**                                          | elles exigent un simulateur — interdit pour cette session                              |
| `supabase test db` (pgTAP)         | **non relancé**                                            | demande une base locale ; I4 n'ajoute aucune migration, donc rien à y vérifier         |

**Ce que la barrière « clés iOS » refuse — vu, pas supposé.** J'ai remplacé
`reading.page.next` par une clé inventée dans `ReadingView.swift` et relancé
`node scripts/check-ios-keys.mjs` : elle échoue (sortie 1) avec « la clé
« reading.page.suivante.inventee » n'existe pas dans le repli français. L'écran
partirait muet en Release. » Fichier restauré aussitôt.

**Ce que la barrière « rien en dur » refuse — vu aussi.** J'ai ajouté dans le
même fichier `Color(hex: "#ff6f5e")`, `.padding(.left, 12)`,
`.font(.system(size: 13))`, `.italic()` et `.textCase(.uppercase)`, puis
relancé `node scripts/check-no-hardcoded.mjs` : **6 violations**, une par règle
— `couleur-en-dur-swift`, `espacement-en-dur-swift`, `propriete-physique-swift`,
`taille-en-dur-swift` et deux `lisibilite-dys-swift`. Les cinq règles de la
charte lisent donc bien le Swift. Fichier restauré, `git status` propre.

**Ce que les épreuves du lot refusent.** Lues, et non comptées :

- `childModeResumesAfterRelaunch` : un modèle **neuf** sur le même Trousseau
  doit reprendre le mode enfant, avec le prénom **relu depuis la base** et
  l'espace parent **fermé**. Elle échouerait si la reprise repartait de
  « Qui joue ? » — le défaut que le lot ferme ;
- `pinReleasesTheResume` : après un code valide, la relance **ne** reprend
  **pas** le mode enfant. Elle échouerait si le marqueur survivait au code,
  c'est-à-dire si un parent était renvoyé en mode enfant au lancement suivant ;
- `deletedProfileDoesNotTrapTheDevice` : un profil absent de la base efface le
  marqueur et ne déverrouille pas l'espace parent ;
- `pageIsNotedOnce` : `record_reading_progress` est appelée **une fois par page
  et par visite** — elle échouerait si un aller-retour réécrivait la même page ;
- `emptyResourceIsRefused` : une ressource sans page pose `error.notFound` au
  lieu d'ouvrir « Page 1 sur 1 » sur du vide ;
- `failedPreferencesKeepTheLibrary` et `failedSaveDoesNotInterrupt` : un confort
  de lecture perdu n'emporte ni la bibliothèque ni la lecture en cours.
- **Ce qu'aucune épreuve ne refuse** : un changement de bornes en SQL (D5), un
  enchaînement voix page → mot → page (D2), et l'atteignabilité d'un mot par
  VoiceOver (D3).

---

## Ce que cet audit n'a pas fait, et pourquoi

- **Aucun écran n'a été ouvert, ni sur simulateur ni sur appareil.** Deux
  appareils d'un autre projet tournent sur cette machine et la consigne était de
  ne pas les déranger ; la mémoire était à 30 % libre. Tout ce qui en dépend est
  au § « Non vérifiable sans appareil ».
- **Aucune épreuve XCUITest n'a été relancée** (captures, accessibilité) : même
  raison.
- **Aucun défaut n'a été corrigé.** C'était la consigne : chaque défaut
  ci-dessus est décrit avec son `fichier:ligne` et ce qu'il faudrait faire, pour
  devenir un lot.
- **Rien n'a été écrit dans `TACHES.md`** : la session de tête le tient, et
  c'est elle qui décidera de rouvrir ou de cocher l'entrée I4.
- **Les lots postérieurs n'ont pas été audités** (I5, I6, I8, I9 ont modifié
  cinq de ces fichiers). Ils n'ont été lus que pour savoir si un défaut d'I4
  avait été refermé depuis. Les cinq défauts ci-dessus sont vérifiés présents
  dans le code d'aujourd'hui.
