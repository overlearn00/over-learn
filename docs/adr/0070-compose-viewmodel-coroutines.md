# ADR 0070 — Compose, `ViewModel`, coroutines : aucun cadre tiers, et une session par processus

**Date :** 2026-12-09 · **Statut :** accepté · **Phase :** A0

## Contexte

Le web n'a **aucun état client** à réhydrater : chaque page de la partie famille
est `force-dynamic`, rendue par le serveur, et les formulaires sont des actions
serveur. [ADR 0049](0049-observable-et-swift-concurrency.md) en a tiré la
conclusion pour iOS : l'état à porter est **pauvre**, parce que la logique est en
base, et il n'y a donc rien à quoi un cadre d'architecture puisse servir.

La conclusion vaut pour Android, mais la plateforme ajoute deux faits qu'iOS n'a
pas, et ils décident la forme :

1. **Le système recrée l'`Activity`** à chaque changement de configuration
   (rotation, bascule clair/sombre, changement de taille de police dans les
   réglages du système, fenêtre redimensionnée) ;
2. **le système tue le processus** quand il a besoin de mémoire, puis relance
   l'application **sur le même écran**, avec un `Bundle` restauré.

Trois options :

1. **Un cadre d'architecture tiers** (Mavericks, Orbit, Decompose, Molecule).
   Même objection qu'[ADR 0049](0049-observable-et-swift-concurrency.md) :
   dépendance lourde au cœur de l'application, vocabulaire qui n'aide pas à
   relire le produit, et des cadres qui brillent sur des états complexes et
   locaux — alors que le nôtre est pauvre par construction.
2. **Un cadre d'injection de dépendances** (Hilt, Koin). Hilt ajoute un
   processeur d'annotations, donc du temps de compilation et une couche de
   génération à déboguer, pour câbler **trois** objets de longue vie.
3. **Compose + `ViewModel` + coroutines, et un conteneur écrit à la main.**

## Décision

**Compose, `ViewModel`, coroutines, `StateFlow`. Aucun cadre d'architecture,
aucun cadre d'injection de dépendances. Une seule `Activity`, et la navigation
par `androidx.navigation.compose`.**

### La forme, en quatre règles

1. **Un `ViewModel` par écran**, qui expose **un seul** `StateFlow<UnEtatImmuable>`
   — une `data class` avec les données chargées, le drapeau de chargement et
   l'erreur éventuelle **sous forme de clé `ui_strings`**, jamais de message brut
   du serveur. Un écran qui expose quatre flux séparés finit par les afficher
   dans des combinaisons impossibles.
2. **Les appels réseau sont `suspend`**, lancés dans `viewModelScope`. Pas de
   `Thread`, pas de `Handler`, pas de `runBlocking`. Un `catch` autour d'un appel
   **relance** la `CancellationException`
   ([ADR 0069](0069-supabase-kt-comme-client.md), écart n° 5).
3. **L'écran collecte avec `collectAsStateWithLifecycle()`**, et pas
   `collectAsState()` : le second continue de collecter quand l'application passe
   en arrière-plan, c'est-à-dire qu'il travaille pour un écran que personne ne
   regarde.
4. **Trois objets de longue vie, et seulement trois**, construits dans
   l'`Application` et vivants pour la durée du processus — les mêmes trois
   qu'iOS :
   - la **session et l'état du compte** (`account_state`) ;
   - le **traducteur** (`ui_strings` + repli embarqué) ;
   - l'**état d'appareil** : enfant actif, verrou parental, marqueur « mode
     enfant engagé » ([ADR 0072](0072-verrou-parental-et-mode-enfant-android.md)).

### Le conteneur, écrit à la main

Un objet `AppContainer`, créé dans `Application.onCreate()`, qui porte le client
Supabase et les trois objets ci-dessus. Il est donné aux `ViewModel` par une
`ViewModelProvider.Factory` (ou les `CreationExtras` d'AndroidX), et aux
`@Composable` qui en ont besoin par un `CompositionLocal`.

**Pourquoi pas Hilt.** Hilt résout un problème que nous n'avons pas : câbler des
dizaines de dépendances à travers des dizaines de modules. Ici il y a **quatre**
objets. Le coût d'Hilt est un processeur d'annotations à chaque compilation, du
code généré à lire quand ça casse, et une notion de portée (`@Singleton`,
`@ActivityRetainedScoped`) à expliquer — pour remplacer une vingtaine de lignes
qu'on peut relire d'un coup d'œil.

Le jour où ces lignes deviennent difficiles à tenir, c'est que l'application a
changé de nature, et cela se discutera dans une ADR. Pas « au cas où ».

### Où vit la session

**Un seul `SupabaseClient`, construit dans `Application.onCreate()`, pour toute
la durée du processus.** Les jetons vivent dans `Auth` et sont persistés par
notre propre `SessionManager` ([ADR 0071](0071-stockage-de-session-android.md)).

Et trois interdits, qui sont le vrai contenu de cette section :

- **Jamais un jeton dans un `ViewModel` ni dans un état Compose.** `Auth` est la
  seule chose qui tient la session ; un écran demande un appel, il ne demande pas
  un jeton.
- **Jamais un jeton, ni un identifiant d'enfant, dans un `SavedStateHandle` ni
  dans un `Bundle` d'état d'instance.** Ces données sont écrites par le système
  **sur le disque**, en clair, pour survivre à la mort du processus. Un jeton
  d'accès posé là sort du stockage chiffré par la petite porte. `SavedStateHandle`
  ne porte que les **arguments de navigation** (un identifiant de ressource, un
  numéro de page), c'est-à-dire ce qui est déjà dans la destination.
- **Jamais un second client Supabase.** Deux clients veulent dire deux boucles de
  rafraîchissement sur le même jeton de rafraîchissement, et un jeton de
  rafraîchissement consommé deux fois **déconnecte** — au milieu d'une série,
  dans le pire des cas.

### Ce qui est interdit, et c'est l'autre vrai contenu de cette ADR

**Aucun cache de données métier. Et sur Android, cela veut dire : aucune base
locale.**

Le réflexe du monde Android est d'ajouter Room et de faire de l'« offline
first ». Ici, non, et pour trois raisons qui ne sont pas du goût :

1. une copie locale de `children`, de `attempts` ou de `badges` est une **seconde
   source de vérité**, et c'est le défaut n° 15 de la revue de la phase D (deux
   écrans comptaient différemment) rouvert par la fenêtre ;
2. elle écrit sur l'appareil des données que `CLAUDE.md` limite au strict
   nécessaire — et l'appareil, ici, est celui que l'enfant tient ;
3. dès qu'on garde « il reste deux essais », on décide quelque chose que
   `record_attempt` est **seul** à pouvoir décider. L'état d'une série se
   redemande par `attempt_session_state` à chaque affichage, comme sur le web et
   comme sur iOS.

**Les deux seules choses en cache** : les textes `ui_strings` (avec le repli
embarqué — c'est le but) et les tokens (compilés dans le binaire).

### Deux pièges propres à Android, et leur réponse

**Le changement de configuration ne doit pas relancer tous les appels.** Un
`LaunchedEffect(Unit) { vm.charger() }` écrit naïvement rejoue à chaque rotation
et à chaque passage en mode sombre, parce que la composition est refaite alors
que le `ViewModel` survit. Règle : **le chargement part de `init` du `ViewModel`**
(une fois par instance, donc une fois par écran), et il est **rejoué au retour au
premier plan** (`Lifecycle.Event.ON_RESUME`), ce qui est la traduction fidèle de
`force-dynamic` : « chaque fois que l'écran est montré, il relit ». Garder à
l'écran le résultat de la dernière lecture pendant une rotation n'est pas un
cache : c'est l'affichage d'une lecture.

**La mort du processus est un allié, pas un problème.** Elle garantit qu'aucun
état local ne survit à une mise en arrière-plan prolongée : l'application
_doit_ savoir se reconstruire depuis la base. Une application qui gardait de
l'état métier en mémoire s'en apercevrait ici, et c'est pourquoi le cas est à
**essayer explicitement en A6** (« Ne pas conserver les activités » dans les
options pour développeurs).

## Conséquences

- **Le mode API explicite (`explicitApi()`) est activé sur `core` dès A1**, tant
  qu'il n'y a presque rien à corriger. C'est l'équivalent de la décision
  d'activer la concurrence stricte de Swift 6 dès I1
  ([ADR 0049](0049-observable-et-swift-concurrency.md)) : l'activer sur une
  application écrite coûte dix fois plus.
- **Une seule `Activity`.** Ce n'est pas un goût d'architecture : c'est la
  condition pour que la pile de retour soit un objet unique et maîtrisable, dont
  [ADR 0072](0072-verrou-parental-et-mode-enfant-android.md) a besoin pour le
  bouton retour système en mode enfant.
- Pas de dépendance d'architecture à faire monter de version, à expliquer, ni à
  retirer un jour.
- Le `ViewModel` d'un écran est **testable sans appareil** si la décision de
  chargement vit dans `core` et que seule la vue reste dans `app`
  ([ADR 0073](0073-tests-android.md)).
- Si un écran devient réellement complexe — le lecteur paginé avec sa synthèse
  vocale et son mot touchable est le candidat, comme sur iOS — la réponse n'est
  pas un cadre tiers mais une **machine à états écrite à la main**, dans `core`,
  avec ses tests. Et une ADR si elle change la forme générale.
