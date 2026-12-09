# Brief A8 — Android : la lecture à voix haute

> **Ce brief est rédigé par Claude**, pas par Ibrahima. Il découle du relevé de
> parité `docs/android/parite-avec-ios.md` § 3, écrit par le lot A6, et de la
> question d'Ibrahima du 2026-12-09 : « il reste quoi en dev pour Android et
> iOS ? ». Aucune phrase de ce fichier n'est une consigne recopiée d'Ibrahima.

## Pourquoi ce lot d'abord

C'est le plus gros écart de parité qui reste sur Android, et **il touche
directement les enfants dys**, pour qui la charte entière est écrite. Le web et
iOS lisent un mot quand l'enfant le touche ; Android ne lit rien.

Le travail d'affichage est **déjà fait** : le texte est rendu mot à mot, chaque
mot est cliquable, et le découpage suit la même règle que le web (les
insécables de la typographie française ne coupent pas). Ce qui manque est au
bout du fil :

```
apps/android/app/src/main/kotlin/fr/overlearn/app/ui/enfant/ModeEnfant.kt:360
    onMot = {},
```

Un lambda vide. Tout le reste du chemin existe.

Conséquence visible aujourd'hui : **le réglage « vitesse de lecture » est
masqué** sur Android (`speech.rate`), parce qu'afficher le réglage d'une voix
qui ne parle pas fait croire à une application cassée. Ce lot le démasque.

## Le périmètre

**Ce que tu possèdes** : `apps/android/app/src/main/kotlin/fr/overlearn/app/ui/enfant/`
(surtout `LecteurEcran.kt`, `LectureViewModel.kt`, `ModeEnfant.kt`) et, si un
modèle doit bouger, `apps/android/core/src/main/kotlin/fr/overlearn/core/enfant/LectureModels.kt`.

**Ce que tu ne touches pas** : la base (aucune migration dans ce lot), le web,
iOS, les autres onglets.

## La référence, et ce qu'il ne faut pas en recopier

iOS a résolu le même problème dans `apps/ios/Overlearn/Child/SpeechReader.swift`
(161 lignes). **Lis-le avant d'écrire**, mais recopie son raisonnement, pas son
code — Android a son propre moteur.

Trois points que ce fichier a déjà tranchés et qui valent ici :

1. **La voix vient du système, dans la langue d'affichage.** Aucun fichier audio
   n'est produit, aucun texte n'est envoyé à un service tiers. C'est une règle
   de vie privée, pas une commodité : le texte lu est celui d'un mineur en train
   de travailler.
2. **La vitesse enregistrée est un facteur autour de 1** (le web écrit
   `utterance.rate = preferences.rate`). Chaque plateforme a sa propre échelle :
   iOS borne entre son minimum et son maximum autour de
   `AVSpeechUtteranceDefaultSpeechRate`. Android a `TextToSpeech.setSpeechRate`,
   où 1.0 est la vitesse normale. **Écris la conversion, et écris pourquoi**,
   comme iOS l'a fait. Un facteur appliqué à la mauvaise échelle donne une voix
   inutilisable sans rien casser.
3. **Le mot prononcé est surligné** à partir de ce que le moteur annonce, pas de
   ce que l'application suppose. Sur Android, c'est
   `UtteranceProgressListener.onRangeStart`.

## Ce qui doit marcher à la fin

- Toucher un mot le prononce et le surligne.
- Un bouton « Écouter » (`speech.listen`) lit la page entière ; « Arrêter »
  (`speech.stop`) l'interrompt.
- Le réglage de vitesse (`speech.rate`) **réapparaît** et agit.
- **Si l'appareil n'a pas de voix dans la langue**, l'écran le dit avec
  `speech.unavailable` et **n'affiche ni le bouton ni le réglage**. Un bouton
  qui ne fait rien est pire qu'un bouton absent. Teste ce chemin : il est au
  moins aussi probable que l'autre sur un appareil d'enfant.
- Quitter l'écran, verrouiller l'appareil ou recevoir un appel **arrête la
  voix**. Une voix qui continue dans la poche est un défaut, pas un détail.

Les clés existent toutes en base : `speech.listen`, `speech.stop`,
`speech.read`, `speech.rate`, `speech.unavailable`. **Aucune migration, aucun
texte nouveau** — et si tu crois en avoir besoin d'un, c'est une décision
d'Aïda, pas la tienne : écris-la dans la PR au lieu de l'inventer.

## Les règles du projet qui s'appliquent ici

- **Aucun texte d'interface dans le code.** Tout vient de `ui_strings`.
- **Aucune couleur en dur, aucun `px` arbitraire.** Les tokens, et seulement eux.
  La barrière `check-android-accent.mjs` exige que tout `LinearProgressIndicator`
  nomme `color` et `trackColor` : Material 3 peint en corail tout ce qui ne dit
  rien, et le corail est réservé au bouton qui fait avancer.
- **Ni texte justifié, ni italique, ni capitales** dans le code applicatif — la
  barrière `lisibilite-dys` le tient.
- **Aucune logique métier côté client.** La vitesse est bornée par
  `set_reading_preferences`, pas par toi. `LectureModels.kt` le dit déjà en
  toutes lettres : « LES BORNES NE SONT PAS ICI. »

## La preuve attendue

**Des captures en clair ET en sombre** de l'écran de lecture : au repos, pendant
la lecture (mot surligné), et dans le cas sans voix. Le parcours de recette
(`scripts/recette-android.sh`) sait déjà :

- attendre la **fin du chargement** et pas seulement l'ouverture de l'écran ;
- **comparer le poids des jumelles** clair/sombre — sous 40 %, il alerte, parce
  qu'une capture beaucoup plus légère que sa jumelle est une capture prise trop
  tôt ;
- **refuser deux captures identiques à l'octet**, en figeant la barre d'état par
  le mode démo du système.

Ajoute les tests `:core` qui valent la peine, et **un test qui prouve la
conversion de vitesse** dans les deux sens : facteur bas → voix lente, facteur
haut → voix rapide, et les bornes respectées.

## Trois leçons de la soirée du 2026-12-09, qui te coûteront du temps si tu les ignores

1. **Une commande qui attend n'est pas une commande qui mesure** — ADR 0078.
   `adb wait-for-device` rend la main dès que le démon répond, bien avant la fin
   du démarrage. Lis `getprop sys.boot_completed`.
2. **Un relevé de machine périme en minutes** quand la machine est partagée.
   Mesure avant d'agir, pas une heure avant.
3. **Une barrière qui ne peut pas échouer ne prouve rien.** Si tu ajoutes un
   contrôle, fais-le échouer exprès avant de l'annoncer.

## La machine

Mac de 16 Go partagé avec un autre projet qui compile du natif. **Vérifie
`df -h /System/Volumes/Data` avant de compiler : sous 30 Go libres, ne démarre
pas** — dis-le plutôt que de lancer. Un seul émulateur à la fois sur la
machine ; si un appareil tourne déjà, **lis son propriétaire**
(`lsof -a -p <pid> -d cwd`) au lieu de le deviner, et ne tue jamais celui d'un
autre. À la fin : émulateur éteint, `./gradlew --stop`, barre d'état rendue.

## Comment finir

Une PR, titre en anglais, portée courte. Le corps dit **ce qui est livré et ce
qui ne l'est pas, avec la raison**. Une capture qui manque se déclare ; elle ne
se remplace pas par une phrase rassurante.
