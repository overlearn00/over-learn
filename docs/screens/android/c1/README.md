# C1 — les captures Android en dette, et ce qui les bloque

**État au 2026-12-10, 13 h 30 : ce dossier ne contient AUCUNE capture, après
DEUX tentatives.** Les deux ont été arrêtées par un appareil d'un autre projet
apparu **pendant** la marche, pas avant son départ. Ce fichier dit pourquoi, ce
que l'instrument prendra quand la machine sera libre, et les constats qui n'ont
pas eu besoin d'appareil.

## Pourquoi il n'y a aucune capture

Le contrôle d'avant-départ ne suffit pas : il mesure un **instant**, et une
marche dure un quart d'heure. Les deux fois, la machine était libre au départ.

### Première tentative — lot L, 11 h 31

| Instant | Événement |
| --- | --- |
| 11:31:30 | `Pixel7_36` démarré par cette session, après vérification : aucun appareil `adb`, aucun simulateur, aucun `qemu`, 61 Gio libres |
| 11:33:33 | `DIPTV_Phone` démarré par l'autre projet — deux émulateurs sur un Mac de 16 Gio |
| 11:31 → 11:48 | marche du lot L : connexion, consentement, code parental, premier enfant, mode enfant, aide, série jouée deux fois, onglet « Cours », lecteur ouvert, page tournée |
| ~11:45 | `vm.swapusage` : 16,9 Gio utilisés sur 17,4 — **522 Mio de swap libre** |
| 11:48 | marche arrêtée, compte éphémère effacé en cascade, `Pixel7_36` éteint (et lui seul) |

Ce Mac a déjà gelé dans cette configuration — deux appareils à la fois sur
16 Gio. La marche a été arrêtée **cinq minutes avant** son premier point de
capture du lot L : ceux du lot L vivent tous à la boucle d'illustration, en
toute fin de section A4.

**La jauge employée ce jour-là était la mauvaise, et c'est consigné pour la
suite.** Un swap presque plein avec 58 % de RAM libre ne décrit pas une machine
en danger : il décrit des pages écrites plus tôt et jamais reprises, que macOS
ne récupère pas. Quand ce Mac a gelé, il avait deux émulateurs **et la RAM
saturée** — les deux ensemble. Les seuils d'arrêt sont donc : **mémoire libre
sous 20 %**, **disque sous 30 Gio**, ou **l'apparition d'un appareil d'un autre
projet**.

### Seconde tentative — lot M, 13 h 22

| Instant | Événement |
| --- | --- |
| 13:22 | contrôle : 0 appareil `adb`, 0 `qemu`, 0 simulateur, 0 démon Gradle, mémoire libre 56 %, disque 52 Gio |
| 13:22 | `Pixel7_36` démarré, `ANDROID_SERIAL` épinglé — « Installed on 1 device », l'appareil d'un autre projet ne peut plus recevoir cet APK |
| 13:23:31 | **un simulateur iOS démarre** : iPhone 17 Pro Max (`0B5F50A1-4947-41C1-9193-EBE30316DA10`) |
| 13:24:45 | la session qui l'a démarré — « IPTV A7 — Réglages et profils Apple », projet DIPTV — s'arrête : **le simulateur reste allumé, sans rien pour le piloter** (aucun `xcodebuild`, aucun `XCTest`, aucun `simctl`) |
| 13:26 | marche arrêtée à l'écran de connexion, compte éphémère effacé en cascade, `Pixel7_36` éteint — le simulateur, lui, est laissé intact : il n'appartient pas à cette session |

La règle du projet est sans condition : **un seul émulateur à la fois, jamais en
même temps qu'un simulateur iOS**. Elle ne distingue pas un simulateur occupé
d'un simulateur oublié, et un simulateur allumé tient de la mémoire dans les
deux cas.

**Ce qui débloquerait la suite n'est pas une mesure, c'est un geste :** que la
session propriétaire éteigne son simulateur
(`xcrun simctl shutdown 0B5F50A1-4947-41C1-9193-EBE30316DA10`). Aucune session
n'éteint l'appareil d'une autre. À noter aussi : « IPTV G7 — Réglages et profils
Android » travaillait au même moment, et peut rallumer un émulateur à tout
instant.

Une capture à moitié de série reste une preuve de ce qu'elle montre — mais il
n'y en a aucune : le parcours n'avait encore photographié aucun écran de ce lot
au moment de l'arrêt. Aucun fichier n'est donc poussé sur `feat/l-illustration-android`.

Effet de bord relevé et réparé : `./gradlew :app:installDebug` installe sur
**tous** les appareils connectés, donc l'APK de debug est allé aussi sur
l'émulateur de l'autre projet. Il y a été désinstallé dans la même session
(`adb -s emulator-5560 uninstall fr.overlearn.app.dev`). La prochaine marche
posera `ANDROID_SERIAL` pour ne jamais recommencer.

### Troisième tentative — lot M, 15 h 34

Machine mesurée **sur une durée** cette fois, et non sur un instant : aucun
appareil tiers, 50 % de mémoire libre, 44 Go de disque. `Pixel7_36` démarré,
compte éphémère créé, APK compilée et installée sur **un seul** appareil
(`ANDROID_SERIAL` posé par le script depuis cette passe).

Le parcours est allé jusqu'à « Choix d'une matière » — soit environ les deux
tiers du chemin, et **une dizaine de minutes avant la ligne 1863**, où le bloc
`if [ "$lot" = m ]` crée le second profil et prend les deux captures de cartes.

**Arrêt à 15 h 43 : un simulateur iOS tiers est apparu** (`iPhone 17 Pro Max`,
démarré par l'autre projet). Un émulateur Android et un simulateur iOS ensemble
sont interdits sur cette machine. Le script a reçu un `TERM`, son `trap` a
effacé le compte éphémère en cascade, puis **seul** `Pixel7_36` a été éteint. Le
simulateur de l'autre projet n'a pas été touché : « abandonné » serait une
déduction, pas un fait, et la décision n'est pas la mienne.

Zéro capture, pour la troisième fois — mais pour la première fois l'arrêt est
venu d'un appareil tiers et non d'une jauge mal lue.

#### Ce que ce tour a appris sur l'instrument

`capturer_du_lot m` n'apparaît nulle part dans le script : j'en ai d'abord
conclu que le lot M n'avait aucun point de capture. **C'était faux.** Le lot M
n'emploie pas ce raccourci : il a son propre bloc `if [ "$lot" = m ]`, qui
appelle `capturer_les_deux` directement, parce qu'il doit d'abord **créer** un
second profil pour montrer les deux états — avec avatar et sans — sur une seule
image. Chercher la forme au lieu de l'effet mène à la mauvaise conclusion.

## Trois constats qui n'ont pas eu besoin de l'appareil

### 1. L'icône de lancement — RÉGLÉ depuis, par la PR #101

**Ce constat n'est plus vrai**, et il est gardé pour la trace. Le
2026-12-10 à 13 h 09, `95d337f` a branché l'icône : `android:icon="@mipmap/ic_launcher"`,
`mipmap-anydpi-v26/ic_launcher.xml`, les trois couches (fond, premier plan,
`monochrome`) recopiées dans `res/drawable`, et une barrière
`scripts/check-android-icone.mjs`. La capture sur un lanceur est donc devenue
possible — elle reste à prendre, avec l'icône thématisée d'Android 13+, qui
emploie la couche `monochrome`.

Au moment du constat, les icônes adaptatives de la PR #98 existaient
(`packages/brand/generated/android/ic_launcher_{background,foreground,monochrome}.xml`)
mais **rien ne les branche dans l'application** :

- aucun `android:icon` ni `android:roundIcon` dans
  `apps/android/app/src/main/AndroidManifest.xml` — le manifeste le dit même en
  commentaire : « PAS D'`android:icon` : l'icône de lancement est un travail de
  charte, décidé avec Aïda en A7 » ;
- aucun dossier `mipmap*` dans `apps/android/app/src/main/res/` ;
- aucune occurrence de `ic_launcher` dans tout `apps/android/`.

À ce moment-là, le lanceur n'aurait montré que l'icône par défaut d'Android,
ce qui ne prouve rien du logo. La preuve hors ligne des trois masques existait
déjà dans `docs/design/preuves/android-masques.png` (PR #98) ; ce qui manquait,
et manque encore, c'est la même icône vue par un vrai lanceur.

### 2. La Recette n'a aucune ressource illustrée : la preuve centrale de la PR #82 est bloquée par le contenu

Lu en REST, en lecture seule, avec la clé publiable (aucune écriture) :

- `texts` : **un seul** texte publié dans toute la base, `courses-budget-demo`
  (niveau 4e), et son `media_id` vaut `null` ;
- `media` : aucune ligne rendue.

Le lot L a besoin de deux écrans pour prouver quoi que ce soit : un texte **avec**
illustration et un texte **sans**. Le second est atteignable, le premier ne
l'est pas. La marche aurait donc fini sur le refus que le script porte lui-même :

> ÉCHEC : aucune ressource illustrée à ce niveau en Recette. […] Ce n'est pas un
> défaut du client : il faut une image PUBLIÉE sur un texte publié de ce niveau,
> posée depuis l'admin.

Ce n'est pas un défaut du client Android et ce n'est pas réparable depuis une
session : seul le workflow de déploiement écrit dans la Recette, et le contenu
est le travail d'Aïda depuis l'administration. **Il faut une image publiée sur
un texte publié avant que la PR #82 puisse porter sa capture centrale.**

### 3. La PR #82 est en conflit avec `main`, sur ce script

Deux fonctions portent le même nom et ne font pas la même chose :

- `main` (PR #80) : `comparer_les_empreintes` sans argument, qui relit toutes les
  empreintes du passage et refuse deux captures identiques à l'octet près ;
- `feat/l-illustration-android` : `comparer_les_empreintes <a> <b>`, qui compare
  deux captures nommées.

La branche L a été écrite avant la fusion de la barrière d'empreintes. Résoudre
ce conflit est un choix de code sur la PR de quelqu'un d'autre : il est signalé,
pas tranché ici.

## Ce que le lot `c1` prendra, quand la machine sera libre

L'instrument est en place dans `scripts/recette-android.sh`, sous
`OVERLEARN_LOT=c1`, aux endroits où les écrans sont déjà :

| Capture | Ce qu'elle montre |
| --- | --- |
| `c1-serie-avec-relire-{clair,sombre}` | une question **avec** texte : « Relire le texte » est posé par la question |
| `c1-serie-sans-relire-{clair,sombre}` | une question **sans** texte : le lien est **absent du vidage**, et c'est la preuve |
| `c1-relecture-depuis-serie-{clair,sombre}` | le texte relu depuis la série, avec « Revenir aux questions » et non « Fermer » |
| `c1-retour-a-la-question-{clair,sombre}` | la question toujours posée après l'aller-retour : relire ne coûte aucun essai |
| `c1-lecteur-voix-au-repos-{clair,sombre}` | le bouton « Écouter » avant toute lecture |
| `c1-voix-surlignage-{1,2}-clair` | deux instants de la même page lue : le mot surligné a bougé, ou la barrière d'empreintes le dit |
| `c1-voix-mot-touche-clair` | un mot touché pendant que la page est lue : le bouton ne prétend plus « Arrêter » ce qu'il n'a pas lancé |
| `c1-voix-absente-{clair,sombre}` | **l'appareil sans aucun moteur vocal** : le bouton a disparu, l'écran dit pourquoi |
| `c1-confort-sans-voix-{clair,sombre}` | sans voix, aucun réglage de vitesse |
| `c1-lecteur-grand-texte-{clair,sombre}` | le plus gros réglage de texte du système (`font_scale 2.0`) |
| `c1-reglages-enfant-{clair,sombre}` | l'écran de réglages que l'enfant ouvre depuis son accueil (A10) |
| `c1-reglages-enfant-interligne-pousse-{clair,sombre}` | la phrase d'exemple après quatre crans d'interligne — et le relevé dit de combien de pixels elle a grandi |
| `c1-reglages-enfant-taille-maximale-{clair,sombre}` | **le plus gros réglage que l'écran propose lui-même**, poussé jusqu'à la borne de la base |
| `c1-reglages-enfant-theme-sombre-choisi` | le thème sombre choisi **dans l'écran**, sans toucher aux réglages d'Android |
| `c1-accueil-sans-rien-{clair,sombre}` | l'accueil d'un élève à un niveau sans contenu : deux vides nommés sur le même écran |
| `c1-vide-carte-du-jour-{clair,sombre}` | la carte du jour qui dit qu'il n'y a rien (`enfant.duJour.vide`) |
| `c1-vide-reprendre-{clair,sombre}` | la bande « Reprendre » vide (`enfant.reprendre.vide`) |
| `c1-vide-bibliotheque-{clair,sombre}` | la bibliothèque de l'onglet Cours sans ressource (`cours.vide`) |
| `c1-vide-progression-{clair,sombre}` | la progression sans aucune donnée (`progres.vide`) |
| `c1-vide-rail-de-badges-{clair,sombre}` | le rail de badges de la progression, encore vide (`badges.rail.vide`) |
| `c1-vide-galerie-de-badges-{clair,sombre}` | la galerie de badges encore vide (`badges.vide`) |
| `c1-vide-matiere-sans-exercice-{clair,sombre}` | une matière proposée, mais sans exercice à ce niveau (`enfant.offre.<code>.vide`) |
| `c1-vide-espace-parent-sans-enfant-{clair,sombre}` | l'espace parent après suppression de tous les profils (`parent.espace.sansEnfant`) |
| `c1-vide-qui-joue-sans-enfant-{clair,sombre}` | « Qui joue ? » sans aucun enfant (`parent.quiJoue.sansEnfant`) |
| `c1-releve.txt` | les mesures que les images ne portent pas (voir ci-dessous) |

Restent à prendre hors du script, à la main sur l'appareil : **l'icône de
lancement sur un vrai lanceur**, et la même **sous l'icône thématisée
d'Android 13+**, qui emploie la couche `monochrome`.

### Un vide se provoque, il ne s'attend pas (A11)

Le compte de cette recette a du contenu, exprès : son enfant est créé au niveau
qui en a, pour que le lecteur et la série soient exercés. **Aucun de ses écrans
n'est donc vide**, et attendre qu'il le devienne serait attendre pour rien.

Le lot `c1` crée donc un **second profil à un niveau sans rien de publié**. Ce
niveau est **calculé** — tous ceux que l'écran propose, moins ceux dont la base
dit qu'ils ont des questions ou de la lecture. L'écrire en dur (« CP ») ferait
une seconde vérité, qui mentirait le jour où Aïda publierait pour le CP.

Sept vides tombent alors en une entrée en mode enfant comme ce profil. Les deux
derniers — l'espace parent et « Qui joue ? » sans aucun enfant — demandent de
**supprimer** les profils, ce qui change l'aiguillage de `account_state()` : ils
se prennent donc à la toute fin, juste avant la suppression du compte. La
suppression d'un profil passe par la boîte qui redemande le code parental
(`delete_child` est le seul chemin, ADR 0055).

**L'étiquette est la preuve.** Un écran nu ne porte aucune étiquette ; un vide
nommé en porte une. Le relevé dit, pour chacun des neuf, si l'écran a dit son
vide ou s'il est resté muet.

### Ce qu'une capture ne peut pas dire, et qui est donc mesuré

Un écran quitté pendant que la voix parle a **exactement la même image** selon
qu'elle se tait ou qu'elle continue dans la poche. Le relevé interroge donc le
service audio, avant et après chaque geste :

- la **pile de focus** (`dumpsys audio`) nomme l'application qui tient le focus
  audio — vide au repos, puisque `VoixDuTelephone` le rend dès que plus rien ne
  parle ;
- les **lecteurs `state:started`** portant `USAGE_ASSISTANCE_ACCESSIBILITY`
  disent qu'un flux sort réellement ; c'est de l'accessibilité et non du média,
  ce qui distingue notre voix de tout le reste de l'appareil.

Même procédé pour l'écran de réglages de l'enfant, où deux affirmations ne se
lisent pas sur une image : **la hauteur du noeud de la phrase d'exemple**, lue
avant et après quatre crans d'interligne, dit que l'aperçu suit vraiment le
réglage ; et l'attribut **`selected`** dit lequel des thèmes et des polices est
choisi, sans qu'une recette ait à juger une teinte. Que l'état choisi soit une
**forme** et non une couleur seule se vérifie ensuite sur la capture, en la
désaturant : une pastille qui ne diffère que par sa teinte devient
indiscernable en niveaux de gris, une coche ou un contour non.

Les gestes mesurés : la page lue, le mot touché par-dessus, **l'écran
verrouillé**, le lecteur **fermé pendant qu'elle parle**, et le **retour aux
questions depuis la relecture**.

### Le moteur vocal est retiré, puis rendu

Le cas « aucune voix installée » ne s'observe qu'en retirant le moteur : la CI
Android tourne sans émulateur (ADR 0074) et un appareil en porte toujours un.
La marche le désactive, sort de l'onglet « Cours » et y revient — c'est ce
geste, et non un redémarrage, qui reconstruit le `VoixDuTelephone` — puis **le
rend**, y compris sur échec, sur Ctrl-C et sur fermeture du terminal, par le
même `trap` que le compte éphémère.

Ce que ce passage exerce exactement : `statut != TextToSpeech.SUCCESS`, aucun
moteur du tout. Le second chemin, `LANG_MISSING_DATA` — un moteur présent sans
voix française — **n'est pas atteignable sur cet AVD** : il ne porte qu'un seul
moteur (`com.google.android.tts`) et retirer les données d'une seule langue ne
s'y commande pas. Les deux mènent au même écran par `disponible = faux`, mais
il faut le dire plutôt que le laisser croire.

## Comment relancer, quand `DIPTV_Phone` sera éteint

Les contrôles sont à refaire **entre deux marches**, pas seulement au départ :
c'est l'erreur qui a coûté les deux tentatives.

```
adb devices                                   # aucun appareil d'un autre projet
pgrep -f qemu-system-aarch64                  # aucun émulateur
xcrun simctl list devices booted              # AUCUN simulateur iOS
memory_pressure | tail -1                     # mémoire libre au-dessus de 20 %
df -h /System/Volumes/Data                    # au moins 30 Gio libres

$ANDROID_HOME/emulator/emulator -avd Pixel7_36 &
ANDROID_SERIAL=emulator-5554 OVERLEARN_LOT=c1 bash scripts/recette-android.sh
```

Puis, sur leurs branches respectives et non sur `main` :
`OVERLEARN_LOT=l` (PR #82, qui attend d'abord une image publiée) et
`OVERLEARN_LOT=m` (PR #81).
