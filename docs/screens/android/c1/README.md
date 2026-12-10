# C1 — les captures Android en dette, et ce qui les bloque

**État au 2026-12-10, 11 h 50 : ce dossier ne contient AUCUNE capture.** Ce
fichier dit pourquoi, ce que l'instrument prendra quand la machine sera libre,
et trois constats qui n'ont pas eu besoin d'appareil pour être établis.

## Pourquoi il n'y a aucune capture

La machine a été reprise par l'autre projet **pendant** la marche.

| Instant | Événement |
| --- | --- |
| 11:31:30 | `Pixel7_36` démarré par cette session, après vérification : aucun appareil `adb`, aucun simulateur, aucun `qemu`, 61 Gio libres |
| 11:33:33 | `DIPTV_Phone` démarré par l'autre projet — deux émulateurs sur un Mac de 16 Gio |
| 11:31 → 11:48 | marche du lot L : connexion, consentement, code parental, premier enfant, mode enfant, aide, série jouée deux fois, onglet « Cours », lecteur ouvert, page tournée |
| ~11:45 | `vm.swapusage` : 16,9 Gio utilisés sur 17,4 — **522 Mio de swap libre** |
| 11:48 | marche arrêtée, compte éphémère effacé en cascade, `Pixel7_36` éteint (et lui seul) |

Sous ce seuil de swap, macOS ne ralentit pas : il tue des process. Ce Mac a
déjà gelé plusieurs soirs dans cette configuration exacte — deux appareils à la
fois sur 16 Gio. La marche a donc été arrêtée **cinq minutes avant** son premier
point de capture du lot L : ceux du lot L vivent tous à la boucle
d'illustration, en toute fin de section A4.

Une capture à moitié de série reste une preuve de ce qu'elle montre — mais il
n'y en a aucune : le parcours n'avait encore photographié aucun écran de ce lot
au moment de l'arrêt. Aucun fichier n'est donc poussé sur `feat/l-illustration-android`.

Effet de bord relevé et réparé : `./gradlew :app:installDebug` installe sur
**tous** les appareils connectés, donc l'APK de debug est allé aussi sur
l'émulateur de l'autre projet. Il y a été désinstallé dans la même session
(`adb -s emulator-5560 uninstall fr.overlearn.app.dev`). La prochaine marche
posera `ANDROID_SERIAL` pour ne jamais recommencer.

## Trois constats qui n'ont pas eu besoin de l'appareil

### 1. L'application Android n'a aucune icône de lancement

Les icônes adaptatives de la PR #98 existent
(`packages/brand/generated/android/ic_launcher_{background,foreground,monochrome}.xml`)
mais **rien ne les branche dans l'application** :

- aucun `android:icon` ni `android:roundIcon` dans
  `apps/android/app/src/main/AndroidManifest.xml` — le manifeste le dit même en
  commentaire : « PAS D'`android:icon` : l'icône de lancement est un travail de
  charte, décidé avec Aïda en A7 » ;
- aucun dossier `mipmap*` dans `apps/android/app/src/main/res/` ;
- aucune occurrence de `ic_launcher` dans tout `apps/android/`.

**Conséquence sur le brief : la capture « les icônes adaptatives sur un vrai
lanceur, sous les masques que l'appareil applique » ne peut pas exister.** Le
lanceur montrerait l'icône par défaut d'Android, ce qui ne prouve rien du logo.
Brancher les icônes est un changement de code que ce lot n'a pas le droit de
faire — il ne corrige rien, il constate. La preuve hors ligne des trois masques
existe déjà, elle, dans `docs/design/preuves/android-masques.png` (PR #98).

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
| `c1-releve.txt` | les mesures que les images ne portent pas (voir ci-dessous) |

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

```
adb devices                                   # aucun appareil d'un autre projet
pgrep -f qemu-system-aarch64                  # aucun émulateur
xcrun simctl list devices booted              # aucun simulateur
df -h /System/Volumes/Data                    # au moins 30 Gio libres
sysctl -n vm.swapusage                        # de la marge, pas 500 Mio

$ANDROID_HOME/emulator/emulator -avd Pixel7_36 &
ANDROID_SERIAL=emulator-5554 OVERLEARN_LOT=c1 bash scripts/recette-android.sh
```

Puis, sur leurs branches respectives et non sur `main` :
`OVERLEARN_LOT=l` (PR #82, qui attend d'abord une image publiée) et
`OVERLEARN_LOT=m` (PR #81).
