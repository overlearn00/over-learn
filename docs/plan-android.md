# Plan Android — A0 à A8

## Ce qu'Ibrahima a demandé, mot pour mot (2026-12-09, 05 h 30)

> D'accord, tu peux faire un plan puis lancer l'android en parallèle et tu supervise tu audite aussi sous un fork. Tu le lance une foiss j'autorise puis les meme instructions dans le même sous chat code. Parce que je vais me coucher

## Une réserve, dite une fois, puis on avance

`docs/plan-ios.md` écrit : « ANDROID (after iOS is validated: same phases A0–A8, **do not start**) ».
iOS n'est pas validé — I3, I4, I5 et la passe qualité I6 restent à faire. Ibrahima décide
de démarrer quand même : c'est sa décision, elle est enregistrée ici, et ce plan la tient.

Ce qu'elle coûte, pour qu'on le sache d'avance : **tout ce qu'iOS découvrira après coup
sera à redécouvrir ou à reporter côté Android.** Les défauts de la recette I2 (D1 à D7)
en sont l'exemple : six d'entre eux étaient des défauts d'**écran**, pas de Swift, et
Android les aurait tous repris tels quels. La parade est dans ce plan : Android suit iOS
d'une phase, jamais devant, et chaque phase Android lit le relevé de recette de la phase
iOS correspondante avant d'écrire une ligne.

## Le principe qui tient tout

**Rien de la logique métier ne se réécrit.** Web, iOS et Android appellent le même
Postgres : les mêmes fonctions SQL, la même RLS, les mêmes codes d'erreur. Android est,
comme iOS, une couche de présentation. Une règle qui n'existerait que dans Kotlin ne
s'appliquerait qu'à un client sur trois.

Deux conséquences pratiques :

- **aucune migration ne sort du travail Android.** Un besoin non couvert par la base
  arrête le lot et remonte à Ibrahima ; la migration est un lot à part, audité ;
- **les écarts avec iOS se voient tout de suite**, puisque les deux appellent les mêmes
  fonctions avec les mêmes arguments.

## Ce qui est déjà prêt, et qui ne coûtera rien

- **`packages/design-tokens/generated/Tokens.kt`** existe et se régénère avec les autres
  sorties. La palette Material 3 sera **remplacée**, jamais étendue — comme pour Tailwind.
- **`ui_strings`** est déjà la source unique des textes, avec son repli français généré.
  Android lit la même table par le même chemin.
- **`docs/ios/parite.md`** recense les 35 écrans du web, leurs appels (RPC et tables) et
  les sept hors périmètre. Ce document sert aux deux plateformes : il n'y a pas de
  `parite-android.md` à écrire, seulement une colonne d'état à tenir.
- Les **points durs** sont déjà nommés par I0 : avatar (le SVG n'est natif nulle part),
  synthèse vocale, verrou parental et mode enfant tenus par des marqueurs locaux qui
  reflètent les cookies du web.

## Les phases

Chaque phase est **un lot, une ou plusieurs PR, fusionnées après CI verte**. Une phase
Android ne commence que lorsque la phase iOS de même rang est fusionnée **et** que son
relevé de recette est lu.

### A0 — inventaire et décisions (documentation et ADR seulement)

Aucun code, aucun SDK à installer, aucun disque consommé. C'est le lot qui démarre cette
nuit.

- lire `docs/ios/parite.md` et les ADR 0054 à 0066, et écrire ce qui **diffère** sur
  Android : stockage de session (Keystore et `EncryptedSharedPreferences` au lieu du
  trousseau), cycle de vie des activités, retour arrière système, permissions ;
- **ADR à écrire** (numéros à partir de 0067, le 0060 étant déjà dupliqué) :
  - disposition du dépôt : `apps/android`, et un module partagé pour l'API, les modèles,
    l'i18n et les tokens — l'équivalent Kotlin d'`OverlearnKit` ;
  - version minimale d'Android : proposer **API 26** et la justifier avec la part
    d'appareils des familles visées ;
  - `supabase-kt` : version, et ce qui change par rapport à `supabase-swift` ;
  - état et concurrence : Compose + `ViewModel` + coroutines, et où vit la session ;
  - verrou parental et mode enfant sur un appareil : les deux marqueurs du web
    (verrou trente minutes, mode enfant engagé), signés et liés au compte ;
  - format de l'avatar, **commun avec iOS** : la décision d'I0 s'applique, on ne la
    reprend pas ;
  - tests : JUnit 5 + Compose UI tests, et ce qui remplace les captures XCUITest ;
  - CI : job Android filtré par chemin sur GitHub Actions — un runner Linux, donc bien
    moins cher qu'un runner macOS ; le cache Gradle est à poser dès le premier jour.

### A1 — fondations

Projet Gradle, `Tokens.kt` branché, polices Fraunces et Lexend auto-hébergées, i18n
(lecture, cache, repli, ICU), configuration d'environnement (URL de recette et clé
publiable **hors du code source**), connexion et déconnexion, thème Automatique / Clair /
Sombre, CI verte.

### A2 — espace parent

Mise en route (consentement, version des CGU, code parental), profils enfants avec la
limite tenue par SQL, « Qui joue ? », verrou et messages de limitation, réglages,
**suppression du compte depuis l'application**, état d'abonnement en lecture seule.

La règle 5.1.1(v) de l'App Store a son équivalent chez Google : la suppression du compte
depuis l'application est exigée, et la page de suppression doit aussi exister sur le web.

### A3 — entraînement de l'enfant

Accueil, série pour les trois types, test de positionnement, page d'aide avec numéros
appelables, sortie du mode enfant par le code.

### A4 — lecture

Lecteur paginé (texte et leçon), confort de lecture synchronisé avec le profil, appui sur
un mot, « Écouter » avec le `TextToSpeech` d'Android (voix française, sur l'appareil).

### A5 — progression et récompense

Progression, « À revoir », badges, éditeur et rendu de l'avatar, message du jour.

### A6 — passe qualité

TalkBack, grandes tailles de police, tablettes, clair et sombre, captures de chaque écran
sous `docs/screens/android/`, essai sur un appareil ancien, et le formulaire **Data
safety** rempli à partir de ce que l'application collecte vraiment : prénom et niveau
scolaire, rien d'autre.

### A7 — Play Console et fiche

Signature, fiche, questionnaire de classification, Data safety, politique Familles si
l'application est listée pour les enfants.

**Le compte existe déjà** (Ibrahima, 2026-12-09) : un compte Google Play
**professionnel**, pas personnel. Rien à acheter, rien à attendre.

**Et le piège des douze testeurs tombe probablement avec lui.** La règle — douze testeurs
inscrits sans interruption pendant quatorze jours avant d'accéder à la production — vise
les comptes **personnels** créés après le 13 novembre 2023. La page d'aide de Google ne
parle pas des comptes d'organisation, et les sources secondaires les tiennent pour
exemptés. **Mais Google ne l'écrit nulle part noir sur blanc** : l'exemption est une
déduction de la portée de sa règle, pas une phrase de sa documentation. Donc, en A7, le
premier geste est de **lire la Play Console elle-même** — elle dit si un test fermé est
exigé pour ce compte — et de ne planifier les quatorze jours que si elle le demande. Les
familles pilotes restent la bonne liste si c'est le cas.

**Aucun agent ne se connecte à la Play Console.** La signature, les clés d'envoi et la
fiche se font au clavier d'Ibrahima, comme pour Apple (ADR 0054).

### A8 — abonnement (bloqué par les prix)

Play Billing + RevenueCat, webhook côté serveur uniquement, porte parentale (le code)
avant tout achat et avant tout lien sortant.

## Comment le travail s'organise cette nuit, et les suivantes

- **Une session Android**, séparée de la session iOS I3, dans son **propre worktree** :
  les deux ne partagent aucun fichier (`apps/ios` d'un côté, `apps/android` de l'autre),
  et chacune a sa branche. C'est ce qui rend le parallèle acceptable ici, alors que la
  règle habituelle est un seul worker à la fois sur un dépôt.
- **Les lots suivants partent par message à la même session**, pas dans une nouvelle :
  A0 fusionné, je lui envoie A1, et ainsi de suite. Ibrahima n'a rien à autoriser entre
  deux lots.
- **Cette session-ci ne code pas.** Elle écrit les briefs, relit les diffs, rejoue les
  contrôles, regarde les captures, vérifie qu'aucune migration ne s'est glissée dans un
  lot, puis fusionne — et regarde l'exécution de recette, `fumee` comprise, après chaque
  fusion.
- **Sobriété machine** : A0 ne consomme rien. Avant A1, la session vérifie l'espace
  disque (`df -h /System/Volumes/Data`) et **n'installe rien de lourd — SDK Android,
  émulateur, Android Studio — sans l'accord d'Ibrahima**. Sous 30 Go libres, elle
  s'arrête et le dit.

## Ce que ce plan ne décide pas

Le calendrier. Android suit iOS d'une phase ; si I4 prend trois nuits, A4 attend. Le seul
jalon à poser tôt est le test fermé de quatorze jours d'A7, parce qu'il se compte en
semaines et pas en nuits.
