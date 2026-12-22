# Déposer Over'Learn sur Google Play

Ce fichier contient deux choses : les **décisions qui ne sont pas les miennes**
(§ 0), et le **mode d'emploi** du dépôt, écrit pour être suivi sans moi (§ 7).
Entre les deux, ce qui a été préparé et vérifié sans compte Google.

C'est le jumeau de `docs/ios/depot-app-store.md`. Les deux documents décrivent
la même application : quand ils se contredisent, l'un des deux a vieilli.

**Rien n'a été branché chez Google.** Aucune fiche créée, aucune clé
d'envoi fabriquée, aucun identifiant saisi, aucun binaire envoyé : l'ADR 0054
réserve le clavier de la Play Console à Ibrahima, et le CLAUDE.md du projet
réserve tout branchement chez un tiers à son accord écrit. Un ADR enregistre une
décision, il ne la prend pas.

**Les règles de Google citées ici ont été lues sur ses pages d'aide le
2026-12-22**, et le numéro de la page est donné à chaque fois
(`support.google.com/googleplay/android-developer/answer/<numéro>`). Elles
changent : avant un dépôt, relire les deux ou trois qui portent une décision.

## 0. Sept décisions, et ce qui arrive si elles ne sont pas prises

Aucune ne peut être prise par un agent. Elles sont dans l'ordre où elles
bloquent : la première bloque tout, la dernière bloque la vitrine.

### 1. Un projet Supabase de production

**C'est le vrai verrou d'aujourd'hui, et il n'est pas de Google.**
`.github/cibles.json` déclare la cible `production` avec ses trois champs
**vides** (`url_web`, `projet_vercel`, `ref_supabase`), et le dépôt n'a que les
environnements GitHub `recette` et `recette-depart`. Tout vit sur Recette, y
compris la clé publiable que l'application Android lit au moment de la
compilation (`apps/android/app/build.gradle.kts:70-79`).

**Si elle n'est pas prise** : techniquement l'envoi passerait et l'application
fonctionnerait — c'est précisément ce qui la rend dangereuse. Les données des
premières familles atterriraient dans la base où la recette écrit et efface.
**Aucun binaire ne part tant que cette ligne est vide.**

### 2. Du contenu publié aux niveaux que l'application propose

**C'est le risque numéro un de ce dépôt, et il est identique à celui d'Apple.**
Les douze niveaux sont semés `is_active = true`
(`supabase/migrations/20261106145000_reference_data.sql:30-41`) et **seule la
Quatrième a du contenu publié**. Un parent qui crée un enfant en CP voit une
application vide.

Le levier existe désormais : le lot N5 a livré l'écran d'administration qui
ouvre et ferme un niveau, et fermer un niveau reste **une écriture dans
`school_levels.is_active`**, sans migration ni déploiement. Il reste à décider
quels niveaux rester ouverts, et à le faire.

**Si elle n'est pas prise** : chez Apple c'est le motif de rejet 2.1. Chez
Google, la politique Familles exige que « le contenu accessible aux enfants soit
approprié aux enfants » et que les réponses de la Play Console soient exactes
(page 9893335) — une fiche qui promet douze niveaux pour un seul servi est une
déclaration inexacte, et c'est un mensonge à des familles avant d'être une
infraction. **C'est aussi cette décision qui choisit lequel des deux jeux de
textes de `docs/fiches-magasins.md` on emploie.**

### 3. Le public cible — quelles tranches d'âge déclarer

La section « Public cible et contenu » demande de cocher des tranches. Les
intitulés de la page d'aide (9867159) sont : _Age 5 and under_, _Ages 6-8_,
_Ages 9-12_, _Ages 13-15_, _Ages 16-17_, _Ages 18 and over_.

Over'Learn vise le CP (six ans) à la Terminale (dix-huit ans) : les tranches à
cocher **incluent donc des enfants**, quelle que soit la façon de les grouper.

**La conséquence est entière et automatique** : « any app with at least one
target age group that includes children must comply with the Families Policy
Requirements » (page 9867159). Le § 3 de ce document dit ce que cela nous coûte
exactement — la réponse courte est : presque rien, parce que l'application ne
montre aucune publicité et ne collecte aucun identifiant d'appareil. Mais c'est
une déclaration qui engage, et Google se réserve de faire sa propre évaluation.

**Si elle n'est pas prise** : la fiche ne peut pas être soumise ; la section est
obligatoire. Prise à la légère dans l'autre sens — cocher « pas conçue pour les
enfants » pour éviter les règles Familles — elle est fausse, et Google le dit :
« if you choose to include imagery and terminology in your app that could be
considered targeting children, this may impact Google Play's assessment of your
declared target audience ».

### 4. La règle du `versionCode`

`versionCode = 1`, écrit à la main dans `apps/android/app/build.gradle.kts:65`.
Play exige un `versionCode` **strictement croissant** d'un téléversement à
l'autre pour un même `applicationId`.

Côté iOS, ce problème est déjà réglé et la raison est écrite : un nombre tapé à
la main « s'oublie exactement une fois, au deuxième envoi, après les dix minutes
de téléversement ». `scripts/ios-archive.sh` le calcule avec
`git rev-list --count HEAD`. **Android n'a pas d'équivalent** : ni script
d'archive, ni règle. C'est l'asymétrie la plus coûteuse entre les deux
plateformes aujourd'hui.

**Si elle n'est pas prise** : le deuxième téléversement est refusé par la Play
Console, avec un message qui parle de `versionCode` et pas de la cause. C'est
dix minutes perdues, puis une recompilation, puis dix minutes encore.

### 5. La clé d'envoi (upload key)

Elle n'existe pas, et c'est voulu : `apps/android/app/build.gradle.kts` ne
déclare **aucun** `signingConfig`, donc une compilation `release` sort non
signée. La clé est **fabriquée et détenue par Ibrahima**, jamais par un agent,
jamais dans le dépôt (règle du projet : aucun agent ne connaît ni n'écrit un
identifiant, nulle part, même temporairement). Le § 6 dit ce qu'elle est et ce
qu'elle n'est pas.

**Si elle n'est pas prise** : il n'y a rien à téléverser. C'est la dernière
étape purement mécanique du dépôt, et la seule qui ne puisse être préparée ici.

### 6. Les textes légaux, validés, et leur adresse publique

La base porte des CGU et une politique de confidentialité publiées
(`legal_documents`, migration
`supabase/migrations/20261106150600_legal_documents_first_version.sql`). Leur
en-tête dit ce qu'elles sont : **« RÉDACTION DE TRAVAIL, à faire relire par un
juriste avant la mise en ligne »**.

Google exige une URL de politique de confidentialité à **deux** endroits : pour
compléter le formulaire Sécurité des données (« Ensure that you've added a
privacy policy; this is required to complete the Data safety form », page 10787469) et avant de remplir la section Public cible (page 9867159). Elle doit
être « active, publicly accessible and non-geofenced URL (no PDFs) »
(page 9888076).

Le site sert déjà la page (`apps/web/app/mentions/[type]/page.tsx`). L'adresse
définitive dépend de la décision 1 : aujourd'hui elle ne peut être que
`https://over-learn.vercel.app/mentions/confidentialite`, qui est **Recette**.

**Si elle n'est pas prise** : le formulaire Sécurité des données ne se valide
pas, et le texte qu'un relecteur ouvrira parle de données de mineurs.

### 7. Le compte d'essai pour la revue, et la liste de testeurs

Google demande des « app access instructions » dans la section Public cible :
un moyen d'ouvrir l'application quand son contenu est derrière une connexion.
Comme chez Apple, il porte une vraie adresse et un vrai mot de passe, donc
**c'est Ibrahima qui le crée et le renseigne** — aucun agent n'en connaît ni
n'en écrit un.

Il lui faut la même chose que pour Apple : un profil enfant **à un niveau où du
contenu est publié**, et un accès ouvert.

**Et la question du test fermé se tranche ici, en regardant la Play Console.**
La page 14151465 s'intitule « App testing requirements for **new personal
developer accounts** » et dit : « Developers with personal accounts created
after November 13, 2023, must run a closed test for their app with a minimum of
12 testers who have been opted in continuously for at least 14 days ».
**Elle ne mentionne les comptes d'organisation nulle part** — ni pour les
inclure, ni pour les exempter. Le compte d'Ibrahima est un compte
d'organisation : l'exemption est donc une **déduction de la portée du titre**,
pas une phrase de Google. Le premier geste d'un dépôt est de **lire ce que la
Play Console affiche pour ce compte** : elle dit elle-même si un test fermé est
exigé. Ne planifier les quatorze jours que si elle le demande.

**Si elle n'est pas prise** : au mieux la revue bute sur une application qu'elle
ne peut pas ouvrir ; au pire on découvre quatorze jours d'attente le soir où on
pensait publier.

## 1. Ce que l'application dit d'elle-même, vérifié dans le code

| Élément              | Valeur                              | Où elle vit                                                   |
| -------------------- | ----------------------------------- | ------------------------------------------------------------- |
| Identifiant          | `fr.overlearn.app`                  | `apps/android/app/build.gradle.kts:59` (ADR 0084)             |
| Identifiant de debug | `fr.overlearn.app.dev`              | `build.gradle.kts:87` — `applicationIdSuffix` du type `debug` |
| Espace de noms       | `fr.overlearn.app`                  | `build.gradle.kts:42`                                         |
| Nom affiché          | `Over'learn`                        | `app/src/main/res/values/strings.xml:15` (`app_name`)         |
| Version commerciale  | `0.1.0`                             | `build.gradle.kts:66` (`versionName`), décidée à la main      |
| `versionCode`        | **`1`, tapé à la main**             | `build.gradle.kts:65` — voir décision 4                       |
| `minSdk`             | 26 (Android 8.0)                    | `build.gradle.kts:63` (ADR 0068)                              |
| `targetSdk`          | 36                                  | `build.gradle.kts:64` (ADR 0068)                              |
| `compileSdk`         | 36                                  | `build.gradle.kts:45`                                         |
| Permissions          | **une seule** : `INTERNET`          | `app/src/main/AndroidManifest.xml:27`                         |
| `queries`            | `android.intent.action.TTS_SERVICE` | `AndroidManifest.xml:44-48` — **ce n'est pas une permission** |
| Sauvegarde           | **désactivée**, deux fois           | `allowBackup="false"` + `dataExtractionRules` (ADR 0071)      |
| Icône de lancement   | **posée**, adaptative, 3 couches    | `mipmap-anydpi-v26/ic_launcher.xml`, engendrée depuis `brand` |
| Signature            | **aucune** — voir décision 5        | aucun `signingConfig` dans `build.gradle.kts`                 |
| Activités            | **une seule**                       | `MainActivity` (ADR 0070)                                     |

**La permission unique, et pourquoi la liste compte autant.** Le manifeste
déclare `INTERNET`, et rien d'autre : ni caméra, ni contacts, ni stockage, ni
notifications, ni localisation. Chaque permission demandée est une ligne de plus
dans le formulaire Sécurité des données et une question de plus dans la tête
d'un parent — et, pour une application qui vise des enfants, certaines sont
**interdites** : la politique Familles dit que « apps solely targeting children
may not request location permission or collect precise location » (page
9893335). Nous n'en demandons aucune des deux façons.

**`queries` n'est pas une permission, et le manifeste le dit déjà.** Depuis
Android 11, une application ne voit plus les autres paquets installés ;
`TextToSpeech` est rendu par un paquet tiers. La déclaration rend visibles les
paquets qui offrent **ce service**, et aucun autre. Aucune donnée n'en sort : le
texte lu ne quitte pas l'appareil.

**`AD_ID` n'est pas demandée, et aucune dépendance ne peut l'ajouter.** La
politique Familles dit qu'une application destinée aux enfants « should not
request AD_ID permission when targeting Android API 33 or higher » — nous visons 36. Le manifeste ne la déclare pas ; et le catalogue de versions
(`apps/android/gradle/libs.versions.toml`) ne contient **ni `play-services`, ni
AdMob, ni Firebase, ni analytics, ni Crashlytics** — relevé refait le
2026-12-22. Or une permission peut arriver par la **fusion** du manifeste d'une
dépendance : c'est pour cela que l'absence est vérifiée des deux côtés, le
manifeste et le catalogue, et pas seulement au premier.

**Le nom affiché écrit `Over'learn`, avec un « l » minuscule** et une apostrophe
typographique : c'est l'orthographe du corpus en base, et la même que sur iOS.
Si la fiche doit porter `Over'Learn`, c'est le corpus qu'il faut changer
d'abord, pas l'application seule — sinon les deux se contrediront sous les yeux
du parent. Voir `docs/fiches-magasins.md`.

## 2. Le formulaire « Sécurité des données », question par question

**Ce formulaire est une déclaration sous la responsabilité d'Ibrahima.** Google
l'écrit sans détour : « You alone are responsible for making complete and
accurate declarations », et « when Google becomes aware of a discrepancy between
your app behavior and your declaration, we may take appropriate action,
including enforcement action » (page 10787469). Ce qui suit est **préparé**, pas
décidé : chaque réponse donne ce qui la fonde, et les deux questions qui n'ont
pas de réponse certaine sont écrites **comme des questions**, à la fin.

Deux définitions de Google commandent tout le reste, et elles ne sont pas celles
qu'on devine :

- **« Collect »** : « transmitting data from your app off a user's device ». Une
  donnée qui ne quitte pas le téléphone n'est pas collectée.
- **« Sharing »** : « transferring user data collected from your app to a third
  party ». Un sous-traitant qui traite « on behalf of the developer and based on
  the developer's instructions » **n'est pas** un partage.

### 2.1 Les deux questions d'en-tête

| Question                                                      | Réponse | Ce qui la fonde                                                                                 |
| ------------------------------------------------------------- | ------- | ----------------------------------------------------------------------------------------------- |
| L'application collecte-t-elle ou partage-t-elle des données ? | **Oui** | Le compte parent et les profils enfants vivent dans Supabase : les données quittent l'appareil. |
| Toutes les données sont-elles **chiffrées en transit** ?      | **Oui** | § 2.4                                                                                           |

### 2.2 Les données déclarées

Toutes sont **collectées**, **aucune n'est partagée**, **aucune n'est
éphémère**, et toutes sont **requises** (l'application ne fonctionne pas sans).
Supabase est un **sous-traitant** au sens de Google et au sens du RGPD : son
hébergement est déclaré dans la politique publiée (« Chez Supabase, dans l'Union
européenne (région Paris) »), ce n'est donc pas un partage à déclarer.

| Type de données Google                          | Ce que c'est chez nous                                 | Finalités à cocher                    | Ce qui le fonde                                                               |
| ----------------------------------------------- | ------------------------------------------------------ | ------------------------------------- | ----------------------------------------------------------------------------- |
| Personal info → **Email address**               | l'adresse du **parent**                                | App functionality, Account management | Politique publiée § 1 ; `Authentification.kt:48` (`signInWith(Email)`)        |
| Personal info → **Name**                        | le **prénom** de l'enfant, et le nom affiché du parent | App functionality, Account management | Politique publiée § 1 ; `PrivacyInfo.xcprivacy` (même dorsale, mêmes données) |
| Personal info → **User IDs**                    | l'identifiant du compte, fabriqué par nous             | App functionality, Account management | `PrivacyInfo.xcprivacy` ; identifiant Supabase Auth                           |
| Personal info → **Other info**                  | le **niveau scolaire** de l'enfant                     | App functionality                     | Politique publiée § 1 : « son prénom et son niveau scolaire. Rien d'autre. »  |
| App activity → **Other user-generated content** | les **réponses** de l'enfant, sa position de lecture   | App functionality                     | Politique publiée § 1 : « ses réponses aux exercices »                        |
| App activity → **Other actions**                | progression, badges, série, avatar, confort de lecture | App functionality, Personalization    | Politique publiée § 1 : « ses préférences de lecture et d'avatar »            |

**Trois choix sont à tenir devant Google, et ils sont assumés.** Ce sont les
mêmes que ceux du § 2 du document Apple, parce que c'est la même dorsale :

1. **« App interactions » reste absent.** Google le définit comme
   « information about how a user interacts with the app. For example, the
   number of times they visit a page or sections they tap on ». Nous
   n'enregistrons ni déplacement, ni appui, ni durée de session pour elle-même.
   Un exercice réglé est le **travail de l'enfant**, pas une statistique de
   navigation — et il est déclaré pour ce qu'il est, une ligne plus haut.
2. **Le travail de l'enfant est déclaré, et non omis.** Garder une donnée sur un
   serveur au-delà de la requête, c'est la collecter au sens de Google, même
   quand elle sert seulement à afficher une progression. Elle ne peut pas non
   plus passer pour « éphémère » : l'éphémère est « only stored in memory and
   retained for no longer than necessary to service the specific request ».
3. **Rien n'est déclaré à des fins publicitaires**, parce qu'il n'y a pas de
   publicité : aucune finalité « Advertising or marketing » n'est cochée, et
   aucune dépendance publicitaire n'existe (§ 1).

**Ce qui ne figure PAS dans la déclaration, et pourquoi.** Le thème, la langue
d'interface et le profil enfant en cours sont dans le `DataStore` local
(`donnees/Reglages.kt:54-56`) ; le jeton de session et les trois marqueurs du
verrou parental sont chiffrés par le Keystore de l'appareil
(`donnees/CoffreSecurise.kt`, ADR 0071). Ces données **ne quittent pas le
téléphone** : au sens de Google elles ne sont pas collectées, donc elles ne se
déclarent pas. Les déclarer serait aussi faux que les taire.

### 2.3 La suppression des données

Google pose deux choses distinctes, et il faut les séparer :

- **La question du formulaire** : « Does your app provide a way for users to
  request deletion of their data? » → **Oui**. La suppression est dans
  l'application elle-même (`apps/web/app/espace-parent/reglages/`, fonction SQL
  `delete_account`, migration `20261106090600_account_deletion.sql`), elle est
  **immédiate et en cascade**, et la politique publiée le dit (§ 5 : « À sa
  suppression, tout est effacé en cascade »).
- **L'exigence de la politique Données utilisateur** (page 9888076) : si
  l'application permet de **créer un compte**, la suppression doit être offerte
  **dans l'application ET par une ressource web**. Voir la question ouverte
  § 2.5.

### 2.4 Le chiffrement en transit

**Oui**, et c'est vérifiable sans croire personne :

- l'application ne parle qu'à Supabase, en HTTPS (`build.gradle.kts:70-79` : une
  URL de projet, une clé publiable) ;
- le manifeste **ne déclare pas** `android:usesCleartextTraffic`, et il n'y a
  **aucun** `networkSecurityConfig` — `app/src/main/res/xml/` ne contient que
  `regles_extraction.xml` ;
- `targetSdk = 36` : depuis API 28, le trafic en clair est **refusé par défaut**.

Le seul texte qui sort en clair est celui que `TextToSpeech` prononce, et il ne
sort pas du téléphone (§ 1).

### 2.5 Les deux questions à trancher, écrites comme des questions

**a. La suppression par une ressource web existe-t-elle vraiment ?**
La politique de Google demande, pour une application qui permet de créer un
compte, un chemin de suppression **hors de l'application**. Le site sert bien
l'espace parent et sa suppression, mais c'est la **même application web** : un
parent qui a désinstallé l'application Android y arrive-t-il sans rien
réinstaller, et l'adresse est-elle publique et nommable dans le formulaire ?
Si la réponse est non, il manque une page publique « supprimer mon compte ».
**C'est une page à écrire, pas une case à cocher** — et ce n'est pas une
décision d'agent de dire qu'elle existe.

**b. Faut-il demander le badge « Committed to follow the Play Families
Policy » ?** Il est optionnel et il se demande (page 10787469). Il est cohérent
avec la décision 3, mais il engage publiquement : c'est une décision d'Ibrahima,
pas une conséquence automatique.

**Une troisième question a été posée, puis fermée dans le code plutôt qu'en
réunion** — elle est écrite ici parce qu'elle se reposera. « Le nom affiché du
parent est-il collecté, ou seulement possible ? » : l'écran de réglages **propose bien le champ**
(`ui/parent/VerrouEtReglagesEcrans.kt:184`), et il est **facultatif**
(`ParentViewModel.kt:273` : `takeIf { it.isNotBlank() }` envoie `null` quand le
parent le laisse vide). Cela ne change pas la ligne « Name » du tableau § 2.2,
qui reste **requise** : le **prénom de l'enfant** relève du même type de
données, et sans lui aucun profil ne se crée. Google demande de déclarer
« required » dès que la fonctionnalité principale a besoin de la donnée.

**La revue de sécurité indépendante (MASA / OWASP MASVS) est, elle, sans
ambiguïté : non.** Elle est optionnelle, payante par le développeur, et Google
précise lui-même qu'elle « may not be scoped to verify the accuracy and
completeness of your Data safety declarations ». Elle n'achète rien ici.

## 3. Le public cible, et ce que la politique Familles nous coûte vraiment

La décision 3 pose que les tranches déclarées incluent des enfants. La
conséquence est automatique : les **Families Policy Requirements** s'appliquent,
et « failure to comply may result in app removal or suspension » (page 9893335).

Voici les huit exigences de cette page, confrontées une par une à ce que fait
l'application. **La réponse courte : nous les tenons déjà toutes, et la plupart
par construction plutôt que par effort.**

| Exigence de Google                                          | Chez nous                                                                                                               | Ce qui le prouve                                                        |
| ----------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------- |
| Contenu approprié aux enfants                               | contenu scolaire, relu et publié par Aïda depuis l'administration                                                       | dépend de la décision 2                                                 |
| Pas une simple `WebView` d'un site                          | application native Compose, une activité, navigation en Compose                                                         | ADR 0070, ADR 0072                                                      |
| Réponses exactes aux trois questionnaires                   | ce document (§ 2, § 3, § 4) les prépare ; Ibrahima les valide                                                           | —                                                                       |
| Pas de transmission d'AAID, IMEI, MAC, SSID, SIM…           | **aucune** : une seule permission, aucune dépendance publicitaire                                                       | § 1, relevé du 2026-12-22                                               |
| Pas de permission de localisation                           | **aucune**                                                                                                              | `AndroidManifest.xml:27`                                                |
| Pas de SDK non approuvé pour un service destiné aux enfants | supabase-kt, ktor, okhttp, AndroidX, Compose. **Aucune connexion par un tiers** : identifiant et mot de passe seulement | `Authentification.kt:48` (`signInWith(Email)`)                          |
| Réalité augmentée                                           | aucune                                                                                                                  | —                                                                       |
| Fonctions sociales, échange entre utilisateurs              | **aucune**                                                                                                              | Politique publiée § 7 : « aucun moyen de communiquer avec l'extérieur » |
| COPPA, RGPD                                                 | hébergement UE, consentement parental horodaté, prénom + niveau seulement                                               | politique publiée § 3, § 4, § 7                                         |

**Le chapitre le plus long de la politique Familles — la publicité — ne nous
concerne pas du tout.** Les SDK publicitaires auto-certifiés, les formats
interdits, les catégories interdites, le traitement « child-directed », l'écran
d'âge neutre : tout cela conditionne « if the app displays ads to children or
users of unknown age ». **L'application n'affiche aucune publicité**, et c'est
une règle du projet avant d'être une conformité. C'est le bénéfice le plus
concret d'une décision prise bien avant ce dépôt.

**L'écran d'âge neutre, qu'il faut savoir ne pas construire.** Google l'exige
pour une audience mixte **afin que les publicités impropres aux enfants n'aillent
qu'aux adultes**. Sans publicité, il n'a rien à filtrer. Et ce que l'application
connaît n'est pas un âge : c'est un **niveau scolaire**, choisi par le parent,
dans un compte de parent. Construire un écran d'âge ici reviendrait à demander
une donnée que la politique publiée promet de ne pas collecter (« pas de date de
naissance »).

**Deux points restent à décider, et ils ne sont pas techniques :**

- **Le programme « Teacher Approved ».** Une application conforme aux règles
  Familles « can opt in to be rated for the Teacher Approved program », sans
  garantie d'être retenue (page 9893335). C'est une candidature, à faire ou non.
- **L'évaluation que Google fera lui-même.** Il se réserve sa propre lecture du
  public cible, et la revue de cette section « can take up to 7 days or longer
  in exceptional cases » (page 9867159). **Ce délai est à compter dans le
  calendrier**, au même titre que les quatorze jours de la décision 7.

## 4. La classification de contenu (questionnaire IARC)

**Elle est obligatoire**, et l'oublier se paie : « To prevent your apps from
being listed as "Unrated", sign in to Play Console and fill out the questionnaire
for each of your apps as soon as possible. **Unrated apps may be removed from
Google Play** » (page 9859455).

Le questionnaire est servi par l'IARC (_International Age Rating Coalition_) et
produit en une fois les notes de plusieurs autorités (PEGI pour l'Europe, ESRB,
USK, et des notes génériques ailleurs) — page 9859655.

Ce que l'application contient, et qui donne les réponses :

| Ce que demande le questionnaire              | Over'Learn                                                      |
| -------------------------------------------- | --------------------------------------------------------------- |
| Violence, peur, sang                         | aucune                                                          |
| Contenu sexuel, nudité                       | aucun                                                           |
| Langage grossier                             | aucun — le corpus est relu et publié par Aïda                   |
| Drogue, alcool, tabac                        | aucun                                                           |
| Jeux d'argent, simulation de jeux d'argent   | aucun                                                           |
| Contenu généré par les utilisateurs, partagé | aucun : les réponses de l'enfant ne sont vues que de son parent |
| Communication entre utilisateurs, chat       | aucune                                                          |
| Partage de la localisation                   | aucun                                                           |
| Achats numériques                            | **aucun aujourd'hui** — voir ci-dessous                         |

**Le piège est l'achat numérique, et il est devant nous, pas derrière.** Le lot
A8 apportera l'abonnement (Play Billing). Or le questionnaire doit être repassé
pour « all app updates where there has been a change to your content or features
that would affect the responses to the questionnaire » (page 9859655). **Le jour
où A8 est livré, la classification se refait** — et la fiche devra aussi déclarer
les achats intégrés. C'est écrit ici pour que ce soit su avant, et non découvert
par un courriel de Google.

Une note peut aussi être **modifiée par une autorité après revue** : si cela
arrive et que les réponses doivent changer, le questionnaire se repasse en
entier (« Start new questionnaire »).

## 5. Les visuels de la vitrine

Les exigences ci-dessous viennent de la page 9866151, consultée le 2026-12-22.
**Elles se contredisent d'un fichier à l'autre** — l'icône veut un canal alpha,
le graphique et les captures le refusent — et c'est pour cela qu'une barrière
les mesure au lieu qu'on les relise le soir du dépôt :
`scripts/check-play-vitrine.mjs`, branchée dans `pnpm guards`.

| Pièce                     | Ce que Google exige                                                                          | Où elle est                                                   |
| ------------------------- | -------------------------------------------------------------------------------------------- | ------------------------------------------------------------- |
| Icône de la fiche         | PNG 32 bits **avec** alpha, 512 × 512, ≤ 1024 Ko                                             | `packages/brand/generated/play/icone-512.png`                 |
| Graphique de présentation | JPEG ou PNG 24 bits **sans** alpha, 1024 × 500, obligatoire                                  | `packages/brand/generated/play/graphique-de-presentation.png` |
| Captures de téléphone     | 2 à 8, PNG 24 bits sans alpha, côtés de 320 à 3840 px, grand côté ≤ 2,3 × petit côté, ≤ 8 Mo | `docs/screens/android/a7-store/` (lot `a7-store`)             |

**Les deux premières sont engendrées, jamais dessinées.** Elles sortent de
`packages/brand/scripts/rendus.mjs`, depuis la même géométrie et les mêmes
tokens que l'icône de lancement et que l'icône iOS. Les régénérer :

```bash
pnpm --filter @over-learn/brand rendus
```

L'icône de la fiche **n'est pas** l'icône de lancement : celle du téléphone est
adaptative et vit en trois couches XML, masquée par le lanceur ; celle-ci est
plate et rendue d'avance, parce que la fiche n'applique aucun masque. C'est la
**tuile**, fond compris, exactement comme pour iOS.

**Le graphique de présentation est obligatoire** — « You must provide a feature
graphic to publish your store listing » — et il n'a aucun équivalent chez Apple.
Il porte la tuile, le nom et une ligne, sur l'indigo de la charte. Il évite ce
que Google déconseille explicitement : pas de blanc pur, de noir ni de gris
foncé ; pas de cadre de téléphone ; aucun badge de magasin ; marges larges,
parce que Google recadre selon la surface où il l'affiche. **La ligne sous le nom
est une proposition** : elle se change dans la constante `BASELINE` de
`rendus.mjs`, et on relance la commande ci-dessus.

**Les captures se prennent en CI, jamais sur le Mac d'Ibrahima** (ADR 0086). Le
lot `a7-store` du workflow `Captures Android` emprunte le parcours de recette et
garde **cinq écrans**, portant les noms de leurs jumelles d'iOS
(`docs/screens/ios/i7-store/`) : `fiche-1-qui-joue`, `fiche-2-accueil-enfant`,
`fiche-3-une-question`, `fiche-4-l-explication`, `fiche-5-la-lecture`. Chacune
en clair et en sombre — **sauf l'explication, prise en clair seulement**, et ce
n'est pas un oubli : changer de thème recrée l'activité, la série reprend où la
base dit qu'elle en est, et la jumelle sombre montrerait la question suivante
sous le nom de l'explication. **Le parcours rend donc neuf images, et Google
n'en accepte que huit** : la neuvième est écartée, et le choix est écrit juste
en dessous.

**Les images sont dans le dépôt depuis le 2026-12-22** (run 50934229098), et
voici ce que ce premier passage réel a appris — rien de cela n'était visible
tant que le chemin n'avait pas tourné.

**a. Google plafonne à huit captures de téléphone, nous en produisons neuf.**
« You can add up to 8 screenshots for each supported device type. » La
**jumelle sombre de « Qui joue ? »** est celle qu'on écarte : c'est l'écran le
plus vide des cinq — un titre, une carte d'enfant, un bouton, et les deux tiers
de la dalle en fond — donc celui dont le second thème apprend le moins. Les huit
retenues sont les cinq écrans en clair, et trois d'entre eux en sombre. **C'est
un choix de vitrine, pas une contrainte technique** : Aïda peut préférer en
écarter une autre, et la barrière l'acceptera tant qu'il y en a huit.

**b. Le dossier reçoit des images qui ne sont PAS de la vitrine.** Le parcours
prend aussi des clichés d'échec et quelques écrans qu'un lot voisin réclame, et
ceux-là tombent dans le dossier du lot en cours quel qu'il soit. Ce passage en a
déposé **quatre** à côté des neuf vraies, dont une nommée
`a7-store-echec-licence-atkinsonhyperlegible.png`. Commitées sans regarder,
elles seraient parties dans une fiche publique — **dont une qui porte le mot
« echec » dans son nom**. La barrière refuse désormais toute image du dossier
qui ne s'appelle pas `fiche-N`. Le script de recette, lui, n'est pas touché :
un cliché d'échec doit continuer d'être pris, c'est à cela qu'il sert.

**c. L'émulateur rend du PNG RGBA**, et Google refuse l'alpha sur une capture.
Mesuré sur les neuf images de ce passage, avant conversion. Le workflow le
retire avant de publier l'artefact (`scripts/play-captures.mjs`) — **mais
seulement si la recette a réussi**, et celle-ci a échoué plus loin (§ 8). Les
images sont donc descendues en RGBA et ont été converties à la main, par le
même script. La barrière a vérifié le résultat.

**d. L'appareil de CI est en 1080 × 2400**, soit un rapport de **2,22**. La
limite de Google est **2,3**. Nous passons, mais **de peu** : si l'AVD du
workflow devait changer de géométrie, c'est la première chose à recalculer. La
barrière échouera d'elle-même si on la dépasse.

**e. Un titre de la Recette porte le mot « Démo ».** La capture de lecture
montre « Démo — Lire une moyenne », parce que c'est le catalogue de Recette qui
est photographié. Ce n'est pas un défaut de l'application, et aucune règle de
Google ne l'interdit — mais **c'est un mot qui n'a rien à faire sur une
vitrine**. Deux façons d'y répondre, et les deux appartiennent à Aïda : publier
une ressource au titre définitif avant de reprendre les captures, ou assumer.

Google recommande enfin, sans l'exiger, de ne pas mettre de texte d'accroche sur
plus de 20 % de l'image, pas d'appel à l'action (« Download now »), pas de mot
de classement (« #1 », « Best »), et d'effacer la barre de notifications. **Nos
captures sont brutes** : c'est ce qui se voit à l'écran, sans cadre ni légende.

Une **vidéo de présentation** est possible et « is not required ». Elle n'existe
pas, et rien ne la demande aujourd'hui.

## 6. La signature de l'application (Play App Signing)

Pour une application nouvelle, Google l'écrit ainsi : « By default, when you
upload your app bundle, your app is automatically enrolled » — et, depuis les
clés récentes, « automatically enrolled in quantum-ready, hybrid signing with
Google-generated keys » (page 9842756). Il n'y a donc **rien à activer**.

Ce qu'il faut comprendre, parce que la confusion entre les deux clés est la
cause la plus commune d'un dépôt bloqué :

|                       | **Clé d'envoi** (upload key)                                        | **Clé de signature** (app signing key)    |
| --------------------- | ------------------------------------------------------------------- | ----------------------------------------- |
| Qui la détient        | **Ibrahima**, et personne d'autre                                   | **Google Play**                           |
| À quoi elle sert      | signer l'app bundle **avant** le téléversement                      | signer les APK **livrés aux téléphones**  |
| Ce que Google en fait | vérifier que c'est bien toi qui envoies                             | la garder                                 |
| Si elle est perdue    | **Google la réinitialise** : « you are not locked out of your app » | **irrécupérable** si tu la gères toi-même |

**La conséquence pour nous est une bonne nouvelle, et il faut la dire :** comme
Google détient la clé de signature, **perdre la clé d'envoi n'est pas une
catastrophe**. On en fabrique une nouvelle, on exporte son certificat, et on
demande « Request upload key reset » dans la Play Console. C'est exactement
l'inverse du monde d'avant, où un trousseau perdu signifiait une application
perdue.

Ce que cela nous impose quand même :

- La clé d'envoi est un **trousseau Java** (`.jks`), RSA 2048 bits ou plus.
  Elle est fabriquée et gardée par Ibrahima. **Elle n'entre jamais dans le
  dépôt**, et aucun agent ne la connaît, ne la lit, ni n'écrit son mot de passe
  où que ce soit — c'est la règle du projet, pas une précaution de ce document.
- Le format d'envoi est l'**app bundle** (`.aab`), pas l'APK.
- `build.gradle.kts` ne déclare **aucun** `signingConfig` aujourd'hui
  (décision 5). Le jour où il en déclarera un, le mot de passe devra venir de
  `local.properties` ou de l'environnement — **jamais d'un fichier versionné**,
  exactement comme l'URL et la clé publiable de Supabase le font déjà
  (`build.gradle.kts:33-39`).

## 7. Le mode d'emploi, dans l'ordre

Écrit pour être suivi un soir de fatigue, par quelqu'un qui ne l'a jamais fait.
Chaque étape dit **ce qu'on voit à l'écran quand elle a réussi** : si ce n'est
pas ce qui s'affiche, ne pas continuer — l'étape suivante échouerait plus loin,
avec un message qui ne parlerait plus de la vraie cause.

> **L'étape 8 ne se fait pas aujourd'hui.** Les étapes 1 à 7 préparent la fiche
> et peuvent se faire tout de suite : elles n'envoient rien. L'étape 8 envoie un
> binaire, et elle est **bloquée par la décision 1** — la base de production
> n'existe pas. Une application distribuée qui parle à Recette met de vraies
> familles dans une base de test.

### Étape 1 — Lire ce que la Play Console dit de ce compte

Avant tout le reste, et avant de prévoir une date : ouvrir la Play Console et
regarder le tableau de bord d'une nouvelle application.

> **Réussi quand** : tu sais si la console réclame un **test fermé** (douze
> testeurs, quatorze jours) pour ce compte, ou non. C'est elle qui tranche la
> décision 7 — pas une page d'aide, qui ne parle que des comptes personnels.

Si elle le réclame, tout le reste tient quand même : c'est la **publication en
production** qui attend, pas la fiche.

### Étape 2 — Créer l'application

Play Console → **Toutes les applications** → **Créer une application**.

| Champ                | Quoi mettre                                                   |
| -------------------- | ------------------------------------------------------------- |
| Nom de l'application | le nom public, 30 caractères — voir `docs/fiches-magasins.md` |
| Langue par défaut    | Français (France)                                             |
| Application ou jeu   | Application                                                   |
| Gratuite ou payante  | Gratuite (l'abonnement viendra par A8, en achat intégré)      |

> **Réussi quand** : la page de l'application s'ouvre sur un tableau de bord qui
> liste les tâches restantes. Cette liste est normale, et c'est elle qui guide
> les étapes suivantes.

**L'`applicationId` ne se choisit pas ici** : il vient du binaire
(`fr.overlearn.app`), et il **ne se change plus** après le premier
téléversement.

### Étape 3 — Remplir « Public cible et contenu »

Play Console → **Contenu de l'application** → **Public cible et contenu**.

Dans l'ordre que la console impose : d'abord déclarer que l'application **ne
contient pas de publicité**, donner les **instructions d'accès** (le compte
d'essai de la décision 7) et l'**URL de la politique de confidentialité**
(décision 6). Ensuite seulement les tranches d'âge (décision 3).

> **Réussi quand** : la section passe en « Terminé » et la console annonce que
> ta déclaration sera **revue** — compter jusqu'à sept jours (§ 3).

### Étape 4 — Remplir « Sécurité des données »

Play Console → **Contenu de l'application** → **Sécurité des données**.

Recopier le § 2 de ce document, ligne par ligne. Les deux questions ouvertes du
§ 2.5 se tranchent **avant** de valider, pas pendant.

> **Réussi quand** : l'aperçu que la console affiche — celui que les parents
> verront sur la fiche — dit « Aucune donnée partagée avec des tiers », liste les
> six types collectés, et porte « Les données sont chiffrées lors de leur
> transfert ». Si l'aperçu dit autre chose que ce que tu voulais, c'est l'aperçu
> qui a raison : une case a été cochée de travers.

### Étape 5 — Remplir la classification de contenu

Play Console → **Contenu de l'application** → **Classification du contenu** →
répondre au questionnaire IARC avec le tableau du § 4.

> **Réussi quand** : la console affiche les notes obtenues (PEGI et les autres)
> et t'envoie un certificat par courriel. L'application n'est plus « Unrated ».

### Étape 6 — Préparer la fiche

Play Console → **Développer** → **Fiche Play Store principale**.

Textes : `docs/fiches-magasins.md` — titre (30), description courte (80),
description complète (4000). **Employer la variante qui correspond à la décision
2**, pas l'autre.

Visuels : les trois pièces du § 5. L'icône et le graphique de présentation sont
déjà dans le dépôt ; les captures demandent l'étape 7.

> **Réussi quand** : la page accepte l'enregistrement sans réclamer de champ.
> Le graphique de présentation est celui qui manque le plus souvent — il est
> obligatoire, et son absence bloque la publication de la fiche.

### Étape 7 — Prendre les captures de la vitrine

Sur GitHub → onglet **Actions** → workflow **Captures Android** → **Run
workflow** → choisir le lot **`a7-store`**.

Compter **trois quarts d'heure** : le travail monte un émulateur, installe
l'application, parcourt le produit et photographie cinq écrans. Le passage du
2026-12-22 a duré 44 minutes, les deux précédents 51 et 47.

> **Réussi quand** : le travail publie un artefact nommé
> `captures-android-a7-store-execution-<n>-<n>` qui contient neuf fichiers
> `…-fiche-N-….png`. **Ne pas attendre un travail vert** : tant que le défaut
> de l'écran des licences tient (§ 8), le travail finit rouge APRÈS avoir pris
> les captures. Ce qui compte est l'artefact et son contenu, pas la pastille.

Ce qu'il faut écarter de l'artefact : tout ce qui ne s'appelle pas `fiche-N`.
Le parcours y dépose aussi des clichés d'échec et des écrans d'autres lots
(§ 5 b), et la barrière les refusera — mais autant ne pas les copier.

Puis, localement : télécharger l'artefact, copier ses `fiche-N` dans
`docs/screens/android/a7-store/`, **en écarter une pour tenir dans les huit de
Google** (§ 5 a), retirer le canal alpha, et vérifier.

```bash
node scripts/play-captures.mjs
```

```bash
node scripts/check-play-vitrine.mjs
```

> **Réussi quand** : « Visuels de la fiche Play : dimensions, canal alpha et
> poids conformes. » Si la barrière parle d'images « qui ne sont pas de la
> vitrine », c'est qu'un cliché d'échec a été copié avec les autres : l'effacer.

La première commande est inutile quand le travail est vert — le workflow retire
alors le canal lui-même. Elle ne l'est pas aujourd'hui, et elle ne coûte rien :
elle laisse en place une image déjà convertie et le dit.

Les commiter **par pull request**, comme tout le reste : le workflow ne commite
rien, et c'est voulu.

### Étape 8 — Fabriquer et envoyer le binaire

**Bloquée par la décision 1.** Quand la production existera, dans l'ordre :

1. Créer la clé d'envoi (§ 6) — Android Studio → **Build** → **Generate Signed
   App Bundle** → **Create new…**. Le mot de passe est tapé par Ibrahima et ne
   va dans aucun fichier du dépôt.
2. Régler le `versionCode` selon la règle de la décision 4.
3. Renseigner l'URL et la clé publiable de **production** dans
   `local.properties` (non versionné) ou dans l'environnement.
4. Produire le bundle : `./gradlew :app:bundleRelease` depuis `apps/android`.
5. Play Console → **Tests** → **Test interne** → **Créer une version** →
   téléverser le `.aab`.

> **Réussi quand** : la version apparaît avec son `versionCode` et la mention
> que Play a signé l'application. Le test **interne** ne passe par aucune revue :
> c'est la voie rapide pour faire essayer l'application à Aïda.

Un envoi refusé à ce moment l'est pour une raison écrite. Les deux plus
probables ici : un **`versionCode` déjà utilisé** (décision 4), et un bundle
**non signé** (décision 5).

## 8. Ce qui reste ouvert côté technique, et qui n'attend personne

- **Pas de script d'archive Android.** iOS a `scripts/ios-archive.sh`, qui
  calcule le numéro de build et signe. Android n'a rien d'équivalent : le bundle
  se fabrique à la main, et le `versionCode` aussi (décision 4). C'est le
  candidat le plus évident à un prochain lot, et il réglerait les décisions 4
  et 5 d'un coup.
- **Aucune barrière ne lit le manifeste FUSIONNÉ.** Le § 1 prouve l'absence
  d'`AD_ID` par deux chemins — le manifeste source et le catalogue de
  dépendances — mais une permission arrive par la fusion, qui n'existe qu'après
  une compilation. Une barrière qui lirait
  `app/build/intermediates/merged_manifests/` après un `assembleRelease` fermerait
  le dernier angle mort. Elle n'est pas écrite.
- **Le parcours de recette Android échoue sur l'écran des licences**, et ce
  n'est pas un défaut de ce lot. Le premier passage réel du lot `a7-store`
  (run 50934229098, 2026-12-22) a pris ses neuf captures, puis a buté quinze
  écrans plus loin : « L'écran des licences n'affiche pas le texte de
  "atkinsonhyperlegible" » (`scripts/recette-android.sh:2746-2749`), après
  **treize minutes** passées à le chercher en faisant défiler. `fraunces` et
  `lexend` sont trouvées, la troisième non. Le compte éphémère a bien été
  effacé, et l'artefact a bien été publié — le workflow est bâti pour cela.
  **Mais tant que ce défaut tient, tout passage de ce workflow finit rouge,
  quel que soit le lot**, et l'étape qui retire le canal alpha est sautée
  (elle est conditionnée au succès). Cela demande son propre lot : c'est
  l'écran des licences de polices qu'il faut regarder, pas la vitrine.
- **La page publique de suppression de compte** (§ 2.5 a) n'existe peut-être
  pas. À regarder avant de remplir le formulaire, pas après.
- **Le texte de la fiche n'est pas tranché** : `docs/fiches-magasins.md` en
  propose deux jeux, Aïda et Ibrahima choisissent.
