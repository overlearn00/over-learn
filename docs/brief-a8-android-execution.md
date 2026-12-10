# Brief A8 — exécution : la voix de la lecture sur Android

> **Ce brief est rédigé par Claude**, pas par Ibrahima. Il **complète**
> `docs/brief-a8-android.md`, qui fait foi : celui-ci est le message
> d'exécution reçu par la session de lot, recopié **verbatim** ci-dessous
> conformément à la règle du projet (« tout brief reçu est recopié verbatim
> dans `docs/` avant de coder »). Aucune phrase de ce fichier n'est une
> consigne recopiée d'Ibrahima.

---

## Contexte transmis avec le brief

Over'Learn est une application éducative pour élèves français (CP à Terminale), en français, anglais et mathématiques. V1 web d'abord (Next.js sur Vercel), puis iOS natif (SwiftUI), puis Android natif (Compose, modules `:core` et `:app`, Gradle 8.14.3). Backend unique : Supabase (Postgres + Auth + Storage + Edge Functions), région EU, projet nommé « Recette ». Un compte parent possède un ou plusieurs profils enfants ; **les enfants n'ont pas de compte**, ils entrent par un « mode enfant ».

Le contenu est géré par Aïda, qui n'est pas développeuse, depuis l'administration.

CE LOT EXISTE PARCE QU'ANDROID EST EN RETARD SUR IOS SUR UN POINT QUI COMPTE POUR UN ENFANT DYS. Le document `docs/android/parite-avec-ios.md` § 3 le dit : la lecture mot à mot est **prête côté affichage** sur Android — le lecteur sait déjà surligner un mot et recevoir un appui — **mais `onMot` ne mène nulle part**. Un brief complet existe déjà : `docs/brief-a8-android.md`. Lis-le, il fait foi ; ce message le rappelle et le cadre.

iOS a déjà cette fonction, dans `apps/ios/Overlearn/Child/SpeechReader.swift` (161 lignes). C'est ta référence, pas ton modèle à recopier : les deux plateformes ont des moteurs de synthèse différents. Un point précis vaut d'être repris, parce qu'il a déjà été tranché une fois — **le réglage de vitesse enregistré est un facteur autour de 1** (le web fait `utterance.rate = preferences.rate`), et iOS le traduit en `AVSpeechUtteranceDefaultSpeechRate * Float(rate)` borné entre un minimum et un maximum. Android devra faire la traduction équivalente vers son propre moteur, et la borner aussi.

Règles non négociables du projet :

- **Aucun texte d'interface dans le code.** Tout vient de la table `ui_strings`. Le repli français `packages/i18n/fallback.fr.json` est **généré**, jamais édité à la main. Traduction manquante → repli `fr`, jamais la clé brute à l'écran. **Attention** : `docs/android/parite-avec-ios.md` § 2 note que `speech.listen`, `speech.stop`, `speech.unavailable` et le réglage `speech.rate` étaient listés comme « écart voulu » avec la mention « Android n'a pas de voix ». Ce lot rend cette mention fausse : **mets le document à jour**, sinon il mentira dans l'autre sens.
- **Aucune couleur, taille, espacement en dur.** Source unique : `packages/design-tokens/tokens.json`, charte v2 d'Aïda. **Ne pas inventer de couleur.** Fond gris chaud, jamais blanc pur. **Un seul accent par écran** : le corail habille le bouton qui fait avancer, et lui seul — attention si tu ajoutes un bouton « Écouter » sur un écran qui a déjà son corail. Ni texte justifié, ni italique, ni capitales ; texte courant ≥ 16 sp, interligne 1,6 à 1,9, cibles tactiles ≥ 44 dp, portés par des tokens.
- **Propriétés logiques uniquement** (`start`/`end`), jamais `left` / `right` : l'arabe viendra.
- **La logique métier vit dans Postgres ou dans des Edge Functions, jamais dans le client**, parce que le web, iOS et Android partagent le même backend : une règle écrite en Kotlin ne s'appliquerait qu'à un client sur trois. Le réglage de vitesse est une **préférence enregistrée en base** (`set_reading_preferences`, ADR 0059) : lis-la, ne la recalcule pas.
- **Jamais `now()` dans la logique métier** : `app_now(parent_id)`.
- **RLS activée sur chaque table, deny par défaut.** Les clients ne lisent que le contenu `published`.
- Données enfant : prénom et niveau scolaire, rien d'autre. **Aucun analytics, aucune publicité, aucun traceur.** Une synthèse vocale qui enverrait le texte à un service distant serait un traceur : la voix doit être **celle du téléphone**, hors ligne.
- Accessibilité : contraste WCAG AA, navigation clavier complète, taille de texte réglable.
- **Tout passe par une pull request.** Aucune poussée directe sur `main`.
- `pnpm guards` regroupe les barrières, et elles lisent le Kotlin : `check-android-liens.mjs`, `check-android-accent.mjs`, plus les barrières communes (`check-secrets.mjs`, `check-i18n-en.mjs`, `check-no-hardcoded.mjs`).
- Commits en anglais, impératif, portée courte, terminés par `Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>`. Corps de PR terminés par `🤖 Generated with [Claude Code](https://claude.com/claude-code)`.
- Rapport final en français, listant chaque point du brief non livré avec sa raison.

CONTRAINTE DE MACHINE, ET ELLE CHANGE CE QUE TU PEUX PROUVER. Le Mac a 16 Go et il est partagé avec un autre projet dont **l'émulateur tourne en ce moment** (`DIPTV_Phone`). Deux émulateurs sur cette machine l'ont déjà gelée plusieurs soirs. **Tu n'ouvriras aucun émulateur et tu n'arrêteras pas le sien.** Tu livres donc le code et les épreuves qui tournent sans appareil ; les captures claires et sombres, obligatoires pour toute PR Android, seront prises plus tard, en une fois, pour plusieurs lots. Dis-le dans ta PR. D'autres sessions travaillent en parallèle sur `packages/` et sur d'autres écrans Android.

## La tâche, verbatim

Donne une voix à la lecture sur Android. Lis d'abord `docs/brief-a8-android.md` : il fait foi, et il est plus détaillé que ce message.

### L'état mesuré

Le chemin d'affichage existe déjà, entièrement :

- `apps/android/app/src/main/kotlin/fr/overlearn/app/ui/enfant/LecteurEcran.kt:58` déclare `onMot: (MotDeLecture) -> Unit` ;
- la ligne 149 le passe à `PageDeTexte` ;
- et `ModeEnfant.kt:360` le branche sur **`onMot = {}`** — une lambda vide.

Tout est posé. Il manque ce qui parle.

### Ce que je te demande

**La voix du téléphone, hors ligne.** Aucun service distant : le texte d'un enfant ne quitte pas l'appareil. C'est une règle de vie privée du projet, pas une préférence technique.

**Le réglage de vitesse vient de la base**, pas d'une constante. C'est une préférence enregistrée (`set_reading_preferences`, ADR 0059), partagée par les trois clients. Elle est un **facteur autour de 1** : traduis-la vers l'échelle du moteur Android et **borne-la**, comme iOS borne la sienne. Une vitesse de 0,1 ou de 4 ne sert personne.

**Le surlignage suit la voix.** C'est tout l'intérêt pour un enfant dys : voir le mot qu'il entend. Le lecteur sait déjà surligner — branche-le sur la progression réelle de la synthèse, pas sur une minuterie qui ferait semblant.

**Un appui sur un mot le fait lire.** C'est ce que `onMot` attendait.

**Et le cas où il n'y a pas de voix.** Tous les téléphones n'ont pas de moteur français installé. `speech.unavailable` existe pour ça : l'écran doit le dire clairement, et le reste de la lecture doit continuer de fonctionner. Un enfant sans moteur vocal ne doit pas se retrouver devant un bouton mort.

### Les pièges, nommés

- **Le cycle de vie.** Une synthèse qui continue de parler quand l'écran est quitté, ou quand le téléphone se verrouille, est un défaut que seule une vraie session révèle. Arrête-la proprement, et dis dans ta PR ce que tu as fait pour ça.
- **Deux lectures enchaînées.** L'audit d'iOS a trouvé exactement ce défaut chez lui (D2 : « Écouter » ment sur son état dès qu'on enchaîne deux lectures). Ne le reproduis pas : l'état du bouton doit suivre l'état réel du moteur.
- **Le focus audio.** Si l'enfant écoute de la musique, que se passe-t-il ? Prends une décision, écris-la.
- **`check-android-accent.mjs`** veille au « un seul accent par écran ». Un bouton « Écouter » en corail sur un écran qui a déjà son corail sera refusé — et la barrière aura raison.

### Comment tu prouves, sans appareil

C'est la contrainte principale de ce lot. Tu ne peux pas entendre, donc **sépare ce qui s'entend de ce qui se teste** :

- la traduction et le bornage de la vitesse, la machine à états du bouton, le choix du mot à surligner, le repli quand aucun moteur n'est disponible : tout cela se teste en JVM, sans appareil. **Écris ces épreuves, et montre-les rouges avant de les faire vertes.**
- ce qui demande une oreille, tu le **nommes précisément** dans ta PR, pour qu'une session avec appareil sache quoi écouter : quel écran, quel geste, ce qu'on doit entendre et voir.

`pnpm guards`, `pnpm lint`, `pnpm typecheck`, les tests `:core` et Compose, `assembleDebug` — chacun nommé dans ta PR avec son résultat. **Pas de `connectedDebugAndroidTest`, pas de captures** : ils demandent un appareil, et tu n'en ouvriras pas.

### Pour finir

Mets à jour `docs/android/parite-avec-ios.md` : la ligne qui dit « Android n'a pas de voix » devient fausse avec ton lot.

Recopie ce brief VERBATIM dans `docs/brief-a8-android-execution.md` en notant en tête qu'il est de Claude, et qu'il complète `docs/brief-a8-android.md`.

N'écris pas dans `TACHES.md` : la session de tête le tient. Ne fusionne pas. Et dis dans ton rapport, en français, tout ce que tu n'as pas pu faire, avec la raison.
