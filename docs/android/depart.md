# Départ Android — ce qui diffère du portage iOS, écran par écran

> Phase **A0** du plan `docs/plan-android.md`. Écrit le 2026-12-09 en lisant
> `docs/ios/parite.md`, les ADR 0045 à 0066 et les fichiers réels du web.
> Aucune ligne de Kotlin, aucun projet Gradle, aucun SDK : A0 ne livre que de la
> documentation.

## Ce que ce document est, et ce qu'il n'est pas

**Il n'est pas une copie de `docs/ios/parite.md`.** Ce fichier-là recense les 35
écrans du web, leurs appels (RPC et tables), leurs clés de texte et les sept
hors périmètre. **Il sert aux deux plateformes** — c'est écrit dans le plan
Android — et il n'y a donc pas de `parite-android.md` à écrire. Un inventaire
recopié divergerait, et c'est la copie la plus permissive qui ferait foi.

Ce document-ci répond à **une seule question**, écran par écran : _qu'est-ce qui
ne se comporte pas comme sur iOS ?_ Un écran sans écart est dit sans écart, en
une ligne, parce qu'une absence d'écart est une information.

Pour les appels, les tables et les clés de texte d'un écran : **toujours
`docs/ios/parite.md`**.

---

## 1. Les cinq écarts qui traversent toute l'application

Ils ne sont pas répétés dans chaque fiche.

### 1.1 Le bouton retour système

Android a, sur **chaque** écran, un retour qui n'appartient pas à
l'application — un bouton ou un geste depuis le bord. iOS n'a rien de tel : son
retour est un bouton **de la barre de navigation**, donc sous notre contrôle.

Conséquence : sur le web, chaque navigation vers `/enfant/**` **rejoue**
`mustEnterChildMode()` côté serveur. Une application ne rejoue rien : le retour
dépile une destination déjà empilée. **La pile de retour est donc la
vulnérabilité**, et [ADR 0072](../adr/0072-verrou-parental-et-mode-enfant-android.md)
en tire six règles. La première les résume : **entrer en mode enfant vide la
pile**, et l'accueil de l'élève en devient la racine.

### 1.2 Le cycle de vie des activités

Trois faits qu'iOS n'a pas, et qui touchent tous les écrans :

| Fait Android                                                                                            | Ce qu'il impose                                                                                                                                       |
| ------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------- |
| L'`Activity` est **recréée** (rotation, clair/sombre, taille de police système, fenêtre redimensionnée) | aucun drapeau d'appareil gardé en mémoire ; le chargement ne repart pas à chaque recréation ([ADR 0070](../adr/0070-compose-viewmodel-coroutines.md)) |
| Le **processus est tué**, puis relancé sur le même écran                                                | la session est relue **et attendue** avant le premier appel ([ADR 0069](../adr/0069-supabase-kt-comme-client.md))                                     |
| `onDestroy` **n'est pas garanti**                                                                       | rien d'important ne s'écrit « à la fermeture » ; le verrou se ferme par le temps mesuré **à la lecture**                                              |

Et un interdit qui vaut partout : **jamais un jeton ni un identifiant d'enfant
dans un `SavedStateHandle` ou un `Bundle` d'état d'instance** — le système les
écrit sur le disque, en clair ([ADR 0070](../adr/0070-compose-viewmodel-coroutines.md)).

### 1.3 Les permissions

L'application déclare **une seule permission** :

```xml
<uses-permission android:name="android.permission.INTERNET" />
```

Et c'est tout. Ce qui n'est **pas** déclaré, avec la raison :

| Permission                                   | Pourquoi pas                                                                                                                                                                                                                                                                |
| -------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `POST_NOTIFICATIONS` (API 33+)               | le seul canal est « dans l'application » ; une notification poussée serait un canal **nouveau**, donc une décision produit et un service tiers (hors périmètre V1, comme APNs côté iOS)                                                                                     |
| `CALL_PHONE`                                 | l'écran d'aide **compose** le numéro, il ne l'appelle pas — voir §5.10                                                                                                                                                                                                      |
| `RECORD_AUDIO`                               | on lit à l'enfant, l'enfant ne parle pas ([ADR 0018](../adr/0018-pas-de-texte-libre-de-l-enfant.md))                                                                                                                                                                        |
| `ACCESS_NETWORK_STATE`                       | une permission déclarée et non employée apparaît dans la fiche Play, et il faut l'expliquer                                                                                                                                                                                 |
| Stockage, photos, caméra, contacts, position | aucun écran n'en approche                                                                                                                                                                                                                                                   |
| `com.google.android.gms.permission.AD_ID`    | **surtout pas** : sa seule présence contredit la fiche Data safety et la politique Familles. Une dépendance transitive peut l'injecter dans le manifeste fusionné — **à vérifier en A6** sur le manifeste fusionné, et à retirer par `tools:node="remove"` si elle apparaît |

**Aucune permission d'exécution à demander**, donc **aucune boîte de dialogue
système** dans tout le parcours. C'est une simplification franche par rapport à
ce qu'on attend d'une application Android, et elle se mérite : elle tient parce
qu'il n'y a ni analytics, ni notification poussée, ni média local.

`TextToSpeech` ne demande aucune permission.

### 1.4 La synthèse vocale : `TextToSpeech` contre `AVSpeechSynthesizer`

C'est l'écart le plus important de tout ce document, et ce n'est pas une
question de qualité de voix.

`AVSpeechSynthesizer` synthétise **sur l'appareil**. Le `TextToSpeech` d'Android
délègue à un **moteur** installé (Google, Samsung, autre), et **certaines de ses
voix synthétisent sur le réseau** : l'API elle-même l'expose
(`Voice.isNetworkConnectionRequired()`, et le trait `FEATURE_NETWORK_SYNTHESIS`).
Une voix réseau choisie par défaut voudrait dire que **le texte d'une leçon lue
par un enfant part chez un tiers**.

C'est contraire à `CLAUDE.md` (« aucun analytics, aucune publicité, aucun
traceur », et la règle d'[ADR 0069](../adr/0069-supabase-kt-comme-client.md) :
rien qui appelle un serveur qui n'est pas le nôtre), et ce serait à déclarer
dans la fiche Data safety.

**Règle, donc, et elle est non négociable :**

1. on énumère les voix (`TextToSpeech.getVoices()`), on **filtre** sur
   `isNetworkConnectionRequired() == false` et sur la locale française ;
2. on n'emploie **jamais** `setLanguage()` seul, qui laisse le moteur choisir :
   on pose une `Voice` explicitement ;
3. si aucune voix française **sur l'appareil** n'existe, le bouton « Écouter »
   affiche un repli lisible — le même esprit qu'iOS quand aucune voix n'est
   installée — et propose d'installer les données vocales. Il ne se rabat
   **jamais** sur une voix réseau ;
4. l'écart de qualité selon l'appareil est assumé, exactement comme sur iOS.

Deux pièges de plomberie, moins graves mais sûrs :

- l'initialisation est **asynchrone** (`OnInitListener`) : le bouton « Écouter »
  n'est actif qu'après ; un appui avant initialisation ne fait rien, sans
  message, et c'est un défaut de recette classique ;
- le moteur se **libère** (`shutdown()`) quand l'écran disparaît, sinon il garde
  la focalisation audio — la musique du parent ne repart pas.

### 1.5 TalkBack contre VoiceOver

Les deux lisent l'écran, et ce qui diffère tient en quatre points :

1. **L'arbre sémantique Compose n'est pas l'arbre des vues.** Une
   `contentDescription` manquante sur une icône la rend muette ; un `clickable`
   sans `onClickLabel` fait dire « appuyez deux fois pour activer », sans verbe.
   Un balayage de l'arbre sémantique est automatisable
   ([ADR 0073](../adr/0073-tests-android.md)), et il ne dit **pas** si
   l'étiquette a du sens.
2. **Un texte est un seul nœud.** C'est le cœur du problème du mot touchable
   (§5.6) : là où le web fait de chaque mot un bouton et iOS compose un `Text`
   interactif, TalkBack lit un paragraphe **d'un bloc** et son exploration au
   doigt intercepte les appuis. Un mot n'est pas une cible accessible sans
   travail explicite.
3. **L'ordre de lecture suit l'ordre de composition.** La décision
   d'accessibilité du web — le contenu d'abord, la colonne latérale ensuite — se
   transpose donc naturellement, comme sur iOS. Rien à faire, mais à **vérifier**
   sur tablette, où la colonne passe à côté.
4. **L'échelle de police va jusqu'à 200 %**, et depuis Android 14 elle n'est plus
   linéaire : les grands textes grossissent moins que les petits. Un `Box` de
   hauteur fixe casse ; les tailles en `sp` suivent, celles en `dp` non. Donc :
   **tout ce qui porte du texte est en `sp`**, et aucune hauteur n'est figée.
   C'est le pendant du Dynamic Type, en plus brutal.

---

## 2. Ce qui ne change pas, et qu'il faut dire

- **Aucune règle métier ne se réécrit.** Mêmes fonctions SQL, même RLS, mêmes
  codes d'erreur. Android appelle et affiche. Une migration ne sort jamais d'un
  lot Android.
- **Les textes viennent de `ui_strings`**, avec le repli français généré. Mêmes
  clés que le web et iOS, sans exception.
- **Les couleurs et les tailles viennent de `Tokens.kt`**, généré. La palette
  Material 3 est **remplacée**, pas étendue
  ([ADR 0067](../adr/0067-organisation-du-depot-pour-android.md)).
- **Rien n'est mis en cache** hors `ui_strings` et les tokens. Pas de base
  locale, pas de Room ([ADR 0070](../adr/0070-compose-viewmodel-coroutines.md)).
- **L'avatar ne se rediscute pas** : la décision d'I0
  ([ADR 0051](../adr/0051-format-des-pieces-d-avatar-pour-le-natif.md)) vaut pour
  les deux plateformes — la géométrie se redessine, les icônes s'embarquent.
  Android suit.
- **Le découpage en pages vient de la base** (`resource_pages`), et le numéro de
  page est enregistré. Android ne pagine pas lui-même, pas plus qu'iOS.
- **Les six écrans hors périmètre restent hors périmètre** (`admin/**` en est
  sorti le 2026-12-26,
  [ADR 0092](../adr/0092-l-administration-est-native-dans-les-deux-applications.md)) :
  `etablissements`, `demo`, `dev/**`, `foundations`, le contenu visiteur de `/`,
  le webhook Stripe. Et **à ne pas laisser arriver par un lien profond** : c'est
  une raison de plus pour que tout lien entrant passe par la machine
  d'aiguillage ([ADR 0072](../adr/0072-verrou-parental-et-mode-enfant-android.md),
  règle 6).

---

## 3. Public et authentification (9 écrans)

| Écran                   | Écart Android                                                                                                                                                                                                                                                                                                                                                                                         |
| ----------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `/`                     | **Sans objet**, comme sur iOS : l'application ouvre sur la connexion ou sur l'aiguillage. Ce qu'il en reste : lire `signUpOpen` (`app_settings`) **avant** d'afficher un bouton d'inscription.                                                                                                                                                                                                        |
| `/connexion`            | Un écart réel : le champ de mot de passe **doit** accepter l'autofill du système (`AUTOFILL_HINT_PASSWORD`), là où le champ de **code parental** doit le refuser (§4.7). Deux champs masqués, deux comportements opposés : c'est exactement le défaut qu'iOS a corrigé en C1/C2 ([ADR 0063](../adr/0063-le-code-parental-ne-va-pas-au-trousseau.md)), et Android a la même marche à ne pas rater.     |
| `/inscription`          | Le lien de confirmation arrive par courriel et ouvre un **navigateur**. Le retour dans l'application se fait par un **App Link** (`android:autoVerify="true"`), qui exige un fichier `assetlinks.json` **sur le domaine** — donc une intervention chez un tiers : **accord d'Ibrahima requis**, question posée en A2. Sans App Link : le parent confirme dans son navigateur, revient et se connecte. |
| `/verifier-courriel`    | Sans écart.                                                                                                                                                                                                                                                                                                                                                                                           |
| `/mot-de-passe-oublie`  | Sans écart. La réponse reste **identique que le compte existe ou non** : ce formulaire ne dit pas qui est inscrit.                                                                                                                                                                                                                                                                                    |
| `/nouveau-mot-de-passe` | Même question d'App Link. Le jeton de récupération arrive dans l'URL : il s'échange par `supabase-kt`, et l'intention entrante est traitée dans `onNewIntent` — pas dans `onCreate`, qui ne se produit pas si l'application est déjà lancée.                                                                                                                                                          |
| `/apres-connexion`      | Ce n'est pas un écran mais une **machine d'aiguillage**, et sur Android elle est **le point d'entrée unique de toute intention** : lancement, App Link, retour depuis les tâches récentes. Même ordre de redirections qu'iOS, et le cas « équipe sans second facteur » mène à l'écran du second facteur de l'application (ADR 0092).                                                                  |
| `/mentions/[type]`      | Le corps est rendu par un mini-balisage maison (`renderBody`). **Aucune bibliothèque Markdown**, et surtout pas un `WebView` : ce serait un moteur de rendu complet, avec sa surface réseau, pour afficher cinq paragraphes. Un `AnnotatedString` construit par le même découpage qu'iOS, parce que c'est un texte **opposable** et que les deux plateformes doivent afficher le même document.       |
| `/auth/callback`        | Remplacé entièrement par `supabase-kt` derrière l'App Link. Sans objet.                                                                                                                                                                                                                                                                                                                               |

---

## 4. Mise en route et côté parent (15 écrans)

| Écran                              | Écart Android                                                                                                                                                                                                                                                                                                                                                                                                          |
| ---------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `/bienvenue` (consentement)        | Sans écart, et **obligatoire** : la version acceptée est horodatée et stockée ([ADR 0010](../adr/0010-consentement-versionne.md)). Un parcours Android qui sauterait cet écran créerait un compte sans consentement.                                                                                                                                                                                                   |
| `/bienvenue/code`                  | Clavier numérique (`KeyboardType.NumberPassword`) **et** refus de l'autofill — voir §4.7.                                                                                                                                                                                                                                                                                                                              |
| `/bienvenue/enfant`                | Sans écart.                                                                                                                                                                                                                                                                                                                                                                                                            |
| `/qui-joue`                        | Le filtre `parent_id` **n'est pas décoratif** : `children` porte une politique de lecture d'assistance, et un compte à la fois famille et équipe verrait sinon tous les prénoms du produit. Android filtre explicitement, comme iOS. **Et** : c'est l'écran que le retour système ne doit **jamais** atteindre depuis le mode enfant.                                                                                  |
| `/espace-parent` (tableau de bord) | Cinq lectures par enfant, en parallèle. Sur un réseau mobile cela se voit, et sur Android plus qu'ailleurs : la mort du processus peut les relancer toutes. Affichage progressif, ou vue de synthèse en base (`docs/ios/logique-a-deplacer.md`, lot **S3**) — à regarder en A2.                                                                                                                                        |
| `/espace-parent/enfants`           | Sans écart. `can_add_child` vient de la base : l'application ne compte rien.                                                                                                                                                                                                                                                                                                                                           |
| `.../enfants/nouveau`              | Sans écart. La limite est un trigger (OL002), pas un contrôle d'écran.                                                                                                                                                                                                                                                                                                                                                 |
| `.../enfants/[id]`                 | La suppression est **définitive et en cascade**. Confirmation destructive explicite, et le même effacement de l'« enfant actif » local. Un `AlertDialog` Compose **survit à la recréation d'activité** seulement s'il est porté par l'état du `ViewModel` : un `remember` tout seul le fait disparaître à la rotation, au milieu d'une confirmation de suppression.                                                    |
| `.../enfants/[id]/progres`         | Sans écart. Le détail réponse par réponse reste fermé par la RLS tant que `attempts_parent_visibility` vaut `aggregate` : ne rien promettre, et dire **pourquoi**, comme le web.                                                                                                                                                                                                                                       |
| `/espace-parent/code`              | `set_parent_pin` rend un **statut** (`ok`/`wrong`/`locked`), pas une exception. Lire la valeur de retour, et la lire par un type scellé ([ADR 0069](../adr/0069-supabase-kt-comme-client.md), écart n° 2).                                                                                                                                                                                                             |
| `/espace-parent/code/oublie`       | « Se reconnecter » veut dire **effacer la session du `SecureStore`** et revenir à la connexion, sans rien conserver — y compris les trois drapeaux d'appareil.                                                                                                                                                                                                                                                         |
| `/espace-parent/verrou`            | **L'écran central du portage**, comme sur iOS. Sur Android il porte en plus la règle 5 du retour : depuis la porte du code, le retour ramène **en mode enfant**, jamais au-delà ([ADR 0072](../adr/0072-verrou-parental-et-mode-enfant-android.md)).                                                                                                                                                                   |
| `/espace-parent/reglages`          | Trois points : le **mot à recopier** pour supprimer le compte vient de `ui_strings` et la comparaison est **exacte, casse comprise** (une recette a supprimé un compte avec « supprimer » en minuscules) ; la **suppression du compte depuis l'application** est exigée par Google comme par Apple, et la page web de suppression doit exister aussi ; le **thème** est un réglage local (`DataStore`), pas un cookie. |
| `/espace-parent/abonnement`        | **Lecture seule en V1**, comme sur iOS, et pour une raison de plus : un achat d'abonnement dans une application Android passe par **Play Billing**, pas par Stripe Checkout (phase A8). L'écran lit `access_state` et **n'affiche aucun bouton d'achat**. Ouvrir une page Stripe dans un navigateur depuis l'application serait un contournement de la facturation de Google.                                          |
| `/espace-parent/messages`          | Le seul canal reste « dans l'application ». Des notifications poussées seraient un canal nouveau, un service tiers et une permission (`POST_NOTIFICATIONS`) : hors périmètre V1, et à ne pas introduire par la petite porte.                                                                                                                                                                                           |

### 4.7 Le code parental et l'autofill : la même marche qu'iOS, un autre nom

[ADR 0063](../adr/0063-le-code-parental-ne-va-pas-au-trousseau.md) a été écrite
parce que **dix** champs de code parental proposaient de s'enregistrer dans le
trousseau, puis de se remplir d'un geste — ce qui annule le verrou : l'enfant
n'a plus qu'à toucher la suggestion au-dessus du clavier.

Android a exactement la même marche, avec un autre mécanisme :

- un champ masqué sans indication est candidat au **cadre d'autofill** (API 26,
  [ADR 0068](../adr/0068-version-minimale-android-api-26.md)) et au gestionnaire
  de mots de passe du système ;
- la parade : **`importantForAutofill = "no"`** (ou
  `setImportantForAutofill(IMPORTANT_FOR_AUTOFILL_NO)`) sur **chaque** champ de
  code parental, posé **au composant** et non à chaque site d'appel — c'est la
  leçon exacte d'[ADR 0063](../adr/0063-le-code-parental-ne-va-pas-au-trousseau.md),
  dont le défaut venait d'un réglage posé sur une seule branche d'un `if` ;
- et le clavier : `KeyboardType.NumberPassword`, posé au même endroit, pour la
  même raison.

Les champs concernés sont les mêmes qu'iOS : porte du code, code oublié (deux
champs), création du code (deux), changement du code (trois), suppression du
compte, suppression d'un profil. **Dix.** Le champ du **mot de passe du compte**,
lui, accepte l'autofill : c'est un mot de passe, et le gestionnaire du parent a
toute sa place.

---

## 5. Mode enfant (11 écrans)

### 5.1 `/enfant/entrer` — disparaît

Ce gestionnaire de route n'existe que parce qu'une page rendue côté serveur **ne
peut pas écrire de cookie**. Une application écrit son drapeau et navigue. **Ne
pas le reproduire par mimétisme** — et sur Android il est remplacé par quelque
chose de plus important : le vidage de la pile de retour
([ADR 0072](../adr/0072-verrou-parental-et-mode-enfant-android.md), règle 1).

### 5.2 `/enfant` — accueil de l'élève

C'est la **racine** du mode enfant, donc l'écran où le retour système met la
tâche en arrière-plan plutôt que de naviguer (règle 2). L'ordre du document porte
une décision d'accessibilité (contenu d'abord, colonne latérale ensuite) : elle
se transpose, et se vérifie sur tablette.

### 5.3 `/enfant/entrainement`

Le **mur d'accès** ne montre jamais de prix à un enfant et ne propose aucun
achat. Sur Android comme sur iOS, c'est une évidence produit **et** une exigence
de boutique. Rien d'autre à signaler.

### 5.4 `/enfant/serie/[id]` — le lecteur d'exercice

Trois écarts, et le premier est le plus coûteux si on le rate :

1. **L'état n'est jamais gardé par le client.** Il se redemande par
   `attempt_session_state`. Sur Android la tentation est double : un `ViewModel`
   qui survit à la rotation **et** une base locale « pour l'hors-ligne ». Les
   deux sont refusées ([ADR 0070](../adr/0070-compose-viewmodel-coroutines.md)).
   Dès qu'on garde « il reste deux essais », on décide ce que `record_attempt`
   est seul à pouvoir décider.
2. **Le retour sur la réponse passe par l'URL sur le web** (`?f=`, `?x=`,
   `?left=`) : la question réglée n'est plus la question en cours. Sur Android
   c'est un état de vue **explicite**, à modéliser avant d'écrire l'écran — sinon
   l'explication disparaît au moment où elle doit être lue. Et il doit survivre à
   la recréation d'activité : porté par le `ViewModel`, pas par un `remember`.
3. **Le retour système au milieu d'une série** n'annule pas la série : il
   remonte à l'accueil de l'élève, et la série se reprend par la base. Rien n'est
   perdu, parce que rien n'était local.

Sur OL012 (exercice dépublié pendant la série), le second appel avec
`p_outcome = 'skipped'` et la poursuite de la série sont à porter tels quels.

### 5.5 `/enfant/lire` — l'onglet « Cours »

Les filtres sont dans l'URL sur le web (`?type=`, `?matiere=`) ; ici, un état de
vue. Il doit survivre à la rotation : un parent qui tourne la tablette ne
remet pas ses filtres à zéro.

### 5.6 `/enfant/lire/[type]/[slug]` — le lecteur paginé

**La plus grosse pièce d'A4**, comme I4 côté iOS, et pour trois raisons qui ne
sont pas les mêmes :

1. **La pagination vient de la base** (`paginate_body` / `resource_pages`) et le
   numéro de page est **enregistré**. Un `Text` Compose qui paginerait tout seul
   casserait « page 2 sur 3 » — et la page enregistrée ne voudrait plus rien dire
   sur les trois clients. Le numéro de page courant est un **argument de
   navigation**, donc il survit à la mort du processus.
2. **La voix** : voir §1.4. L'exigence « rien ne sort de l'appareil » n'est pas
   automatique sur Android ; elle se **code**.
3. **Toucher un mot le fait lire**, et c'est ici que TalkBack change la nature du
   problème. Sur le web, chaque mot est un bouton avec un seul arrêt de
   tabulation. En Compose, un mot touchable dans un paragraphe est une
   **annotation** dans un `AnnotatedString` — ce n'est pas un nœud d'accessibilité
   séparé, et l'exploration au doigt de TalkBack intercepte les appuis. Donc, et
   c'est à décider en A4 **avant** d'écrire l'écran : il faut un **second chemin**
   vers la même fonction quand un lecteur d'écran est actif (une action
   personnalisée sur le paragraphe, ou une lecture mot à mot pilotée autrement).
   Reproduire le geste du web et considérer que TalkBack « verra bien » donnerait
   un écran inutilisable pour qui en a le plus besoin.

L'adresse signée de l'illustration **expire** : pas de cache d'image à longue
durée, sur aucune plateforme.

### 5.7 `/enfant/progres` · 5.8 `/enfant/badges` · 5.9 `/enfant/avatar`

Sans écart Android, sinon les règles déjà posées : **pas de pourcentage, pas de
classement, pas de rouge** ; les icônes de badge sont des formes dessinées
(même famille de problème que l'avatar, tranchée par
[ADR 0051](../adr/0051-format-des-pieces-d-avatar-pour-le-natif.md)) ; et
**aucun contrôle de déblocage côté client** — la base refuse une pièce non
gagnée.

### 5.10 `/enfant/aide` — la carte d'aide, et un écart qui compte

Les trois numéros (`119`, `3114`, `15`) sont dans le code, volontairement ; leurs
libellés sont dans `ui_strings`.

Sur iOS, un lien `tel:` ouvre le composeur, numéro prérempli, et c'est l'effet
voulu. Sur Android il y a **deux** intentions, et une seule est acceptable :

| Intention            | Effet                                                               | Permission   | Notre choix |
| -------------------- | ------------------------------------------------------------------- | ------------ | ----------- |
| `Intent.ACTION_DIAL` | ouvre le composeur, numéro prérempli, **l'appel reste à confirmer** | aucune       | **oui**     |
| `Intent.ACTION_CALL` | **passe l'appel** immédiatement                                     | `CALL_PHONE` | non         |

`ACTION_CALL` est refusé pour deux raisons qui vont dans le même sens : il
demanderait une permission dangereuse — donc une boîte de dialogue système dans
un parcours d'enfant en détresse — et il **passerait l'appel** sur un appui
accidentel. Un enfant qui touche par curiosité ne doit pas déclencher le 15.

Et le reste tient : **rien n'est journalisé, aucune notification n'est créée**.

### 5.11 `/enfant/reglages` — confort de lecture et thème

Le thème de l'enfant voyage avec ses préférences de lecture
([ADR 0044](../adr/0044-choix-du-theme-et-trois-teintes-de-la-charte.md)) : il
faut donc à la fois le réglage local (quel thème peindre **avant** de savoir qui
joue) et la synchronisation au moment où le profil est choisi.

Écart Android : les valeurs sont **bornées côté serveur** et une valeur hors
liste est **refusée**, pas ramenée (OL070, OL071,
[ADR 0059](../adr/0059-preferences-de-lecture-ecrites-par-la-base.md)). D'où le
`coerceInputValues = false` du décodeur JSON
([ADR 0069](../adr/0069-supabase-kt-comme-client.md), écart n° 3) : coercer
côté client ferait exactement ce que la base refuse de faire.

---

## 6. Le formulaire Data safety de Google, rempli

Google exige cette déclaration pour toute fiche Play, et **la fausser est un
motif de retrait**. Elle est remplie ici à partir de ce que l'application
collecte **vraiment** — c'est-à-dire de ce que le web collecte, puisque c'est la
même base. À déposer en **A6/A7**, à relire contre le code à ce moment-là.

### 6.1 Données collectées

| Catégorie Google                                | Donnée réelle                                                          | Obligatoire ? | Pourquoi                                          | Partagée ? |
| ----------------------------------------------- | ---------------------------------------------------------------------- | ------------- | ------------------------------------------------- | ---------- |
| Informations personnelles › Adresse e-mail      | le courriel du **parent** (identifiant du compte)                      | oui           | gestion du compte, connexion                      | non        |
| Informations personnelles › Nom                 | le nom d'affichage du parent (facultatif) et le **prénom** de l'enfant | non / oui     | fonctionnalité de l'application                   | non        |
| Informations personnelles › Autres informations | le **niveau scolaire** de l'enfant                                     | oui           | choisir les exercices et les textes de son niveau | non        |
| Activité dans l'application › Interactions      | tentatives, séries, progression, pages lues, badges                    | oui           | fonctionnalité de l'application                   | non        |
| Activité dans l'application › Autres actions    | préférences de lecture, thème, avatar choisi                           | non           | personnalisation                                  | non        |

**Et rien d'autre.** Sur un enfant : **prénom + niveau scolaire**, règle de
`CLAUDE.md`, tenue mot pour mot.

### 6.2 Données **non** collectées — à cocher « non » sans hésiter

Position · contacts · agenda · photos et vidéos · fichiers · audio · SMS ·
historique de navigation · applications installées · **identifiants publicitaires**
· identifiants d'appareil · informations de santé · informations financières (en
V1 : aucun achat dans l'application) · journaux de plantage · diagnostics ·
**analytique**.

Ce dernier mérite d'être dit à voix haute : **il n'y a aucun SDK d'analytique,
aucun rapport de plantage commercial, aucun Firebase**
([ADR 0069](../adr/0069-supabase-kt-comme-client.md)). Le réflexe du monde
Android est d'ajouter Crashlytics au premier jour ; le faire changerait cette
déclaration et la politique applicable.

### 6.3 Les trois réponses de pratiques de sécurité

| Question de Google                                             | Réponse | Justification                                                                                                                                                                                                                                                                                                                    |
| -------------------------------------------------------------- | ------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Les données sont-elles chiffrées en transit ?                  | **oui** | HTTPS vers le projet Supabase, sans exception. Aucun appel en clair, aucune voix réseau (§1.4).                                                                                                                                                                                                                                  |
| L'utilisateur peut-il demander la suppression de ses données ? | **oui** | `delete_account` **depuis l'application** (écran Réglages) et une page de suppression **sur le web** — Google exige les deux, et la seconde doit être accessible sans installer l'app.                                                                                                                                           |
| Les données sont-elles transmises à des tiers ?                | **non** | Supabase est notre **sous-traitant** (hébergement de notre base, région EU), pas un tiers destinataire. La définition de Google exclut le transfert à un prestataire agissant pour notre compte : **à confirmer mot pour mot sur le formulaire au moment du dépôt**, parce que c'est la ligne qu'un relecteur de Google regarde. |

### 6.4 Ce que le formulaire ne couvre pas, et qui vient avec lui

- **La politique Familles.** Si la fiche déclare un public cible incluant les
  enfants, la politique « Familles » de Google s'applique : pas de publicité
  comportementale, pas de SDK non approuvé, lien de confidentialité obligatoire,
  et **interdiction de collecter l'identifiant publicitaire**. Nous y sommes
  déjà, par construction — mais la déclaration du **public cible** est une
  décision de fiche, en A7, et elle a des conséquences (un refus se répare en
  semaines).
- **Le questionnaire de classification du contenu** : à part, en A7.
- **Le piège de calendrier d'A7**, redit ici parce qu'il se compte en semaines et
  pas en nuits : un compte développeur personnel créé depuis 2023 doit passer un
  **test fermé de douze testeurs pendant quatorze jours** avant toute mise en
  production. Douze personnes réelles, et deux semaines de calendrier.

---

## 7. Ce que ce document ne dit pas

- **Aucune maquette Android.** Le plan dit « pas de maquette : on développe
  directement » ; les écrans se décident sur captures en revue de PR.
- **Aucun ordre d'écran.** Les phases A1 à A5 du plan le fixent déjà.
- **Aucun nom de classe Kotlin.** Les nommer ici reviendrait à décider
  l'architecture dans un inventaire — c'est le choix fait par
  `docs/ios/parite.md`, et il a bien tenu.
- **Aucune version de bibliothèque hors celles tranchées par les ADR.** Le
  catalogue de versions est livré en A1.
