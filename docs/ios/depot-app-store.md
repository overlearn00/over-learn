# Déposer Over'Learn sur l'App Store

Ce fichier contient deux choses : les **décisions qui ne sont pas les miennes**
(§ 0), et le **mode d'emploi** du dépôt, écrit pour être suivi sans moi (§ 6).
Entre les deux, ce qui a été préparé et vérifié sans compte Apple.

**Rien n'a été branché chez Apple.** Aucun compte ouvert, aucune fiche créée,
aucun certificat demandé, aucun identifiant saisi : l'ADR 0054 réserve le
clavier d'App Store Connect à Ibrahima, et le CLAUDE.md du projet réserve tout
branchement chez un tiers à son accord écrit. Un ADR enregistre une décision, il
ne la prend pas.

## 0. Cinq décisions, et ce qui arrive si elles ne sont pas prises

Aucune ne peut être prise par un agent. Elles sont dans l'ordre où elles
bloquent : la première bloque l'envoi, la dernière bloque la vente.

### 1. Les textes légaux, validés, et leur adresse publique

CGU et politique de confidentialité, relues et publiées à une URL qui répond.

**Si elle n'est pas prise** : la fiche App Store ne peut pas être enregistrée —
l'URL de confidentialité est un champ obligatoire. Et le texte parle de données
de mineurs : c'est le genre de page qu'un relecteur ouvre vraiment.

### 2. Le compte de démonstration pour la revue d'Apple

Apple exige un compte qui marche, avec du contenu visible. Il porte une vraie
adresse et un vrai mot de passe, donc **c'est toi qui le crées et qui le
renseignes dans la fiche** — aucun agent n'en connaît ni n'en écrit un
(ADR 0054, et la règle du projet : aucun identifiant dans aucun fichier).

Il lui faut : un profil enfant **à un niveau où du contenu est publié**, et un
accès ouvert, sinon le relecteur tombe sur le mur d'abonnement au lieu de l'app.

**Si elle n'est pas prise** : rejet quasi certain, avec le motif « nous n'avons
pas pu évaluer l'application ». C'est une semaine perdue par aller-retour.

### 3. Du contenu publié aux niveaux que l'application propose

**C'est le risque numéro un de ce dépôt.** L'application laisse choisir un
niveau du CP à la Terminale ; aujourd'hui **seule la Quatrième a du contenu
publié**. Un relecteur d'Apple qui crée un enfant en CP voit une application
vide.

Deux façons de la prendre, et les deux conviennent :

- publier du contenu aux niveaux annoncés ; ou
- **n'annoncer que les niveaux servis** — restreindre la liste des niveaux
  proposés, ce qui est une ligne de données, pas de code.

**Si elle n'est pas prise** : rejet au titre 2.1 (« Performance : app
complète »), le motif de rejet le plus courant pour une première soumission.

### 4. La classification par âge et la catégorie

Ma recommandation : **Éducation, 4+, hors catégorie « Kids »**. La catégorie
« Kids » impose de choisir une tranche (5 et moins / 6-8 / 9-11), ce qui
exclurait les lycéens que l'application vise aussi, et elle interdit tout lien
sortant non filtré.

**Si elle n'est pas prise** : la fiche ne part pas ; le questionnaire d'âge est
obligatoire. Pris à la légère, il est aussi difficile à corriger après coup —
une classification trop basse engage sur ce que l'app peut contenir plus tard.

### 5. Un projet Supabase de production

Tout vit encore sur **Recette**, y compris la clé publiable embarquée dans
l'application (`apps/ios/Config/Local.xcconfig`). Une application distribuée qui
parle à la base de recette met de vraies familles dans une base de test.

**Si elle n'est pas prise** : techniquement l'envoi passe et l'app fonctionne —
c'est précisément ce qui la rend dangereuse. Les données des premières familles
atterrissent là où les tests écrivent et effacent.

Une sixième ligne, pour Aïda seule et sans rapport avec Apple : la clé
`error.offline` manque dans `ui_strings` (§ 5). **Posée le 2026-12-10** par la
migration `20261210020000_ui_strings_english_parity_and_offline.sql`, en
valeur initiale : Aïda la reformule depuis l'administration.

## 1. Ce que l'application dit d'elle-même, vérifié dans le code

| Élément             | Valeur                                           | Où elle vit                                                              |
| ------------------- | ------------------------------------------------ | ------------------------------------------------------------------------ |
| Identifiant         | `fr.overlearn.famille`                           | `apps/ios/Config/Overlearn.xcconfig:71`                                  |
| Nom affiché         | `Over'learn`                                     | `apps/ios/Overlearn/Info.plist`                                          |
| Version             | `0.1.0`                                          | `OVERLEARN_MARKETING_VERSION`, décidée à la main                         |
| Numéro de build     | **calculé** (`375` au 2026-12-09)                | `git rev-list --count HEAD`, posé par `scripts/ios-archive.sh`           |
| Cible               | iOS / iPadOS 17                                  | `apps/ios/project.yml` (ADR 0046)                                        |
| Appareils           | iPhone **et** iPad                               | `TARGETED_DEVICE_FAMILY: '1,2'` (ADR 0047)                               |
| Chiffrement         | exempt (`ITSAppUsesNonExemptEncryption = false`) | `Info.plist`                                                             |
| Équipe de signature | **vide**                                         | `Overlearn.xcconfig:67` — c'est Ibrahima qui la remplit                  |
| Icône d'application | **posée** (1024 × 1024, sans canal alpha)        | `AppIcon.appiconset`, copie de `packages/brand/generated/ios` (ADR 0088) |
| Options d'export    | `app-store-connect`, signature automatique       | `apps/ios/ExportOptions.plist`                                           |
| Capacités           | **une seule** : accès au Trousseau               | `apps/ios/Overlearn/Overlearn.entitlements`                              |

**D'où vient le numéro de build, et pourquoi pas un nombre tapé.** App Store
Connect exige `CFBundleVersion` strictement croissant pour une même version
commerciale ; un nombre écrit à la main s'oublie exactement une fois, au
deuxième envoi, après les dix minutes de téléversement. Il vient donc du nombre
de commits (`git rev-list --count HEAD`), que `scripts/ios-archive.sh` passe à
`xcodebuild`. Il croît à chaque commit, il est le même pour tout le monde, et il
nomme exactement le code envoyé. La version **commerciale**, elle, se décide :
elle est écrite dans `apps/ios/Config/Overlearn.xcconfig`.

**Les capacités, et pourquoi il n'y en a qu'une.** Le fichier de droits ne
demande que `keychain-access-groups`, sans quoi `securityd` refuse le Trousseau
(-34018) et la session ne survit pas à la connexion. Pas de notifications, pas
d'iCloud, pas d'achat intégré, pas de groupe d'applications : chaque capacité
déclarée doit exister chez Apple au moment de la signature, et une capacité
inutile est une signature qui échoue sans raison lisible.

**Les clés d'`Info.plist`, et celles qui n'y sont pas.** Aucune clé
`NS…UsageDescription` n'est présente, et c'est volontaire : l'application
n'accède ni au micro, ni à la caméra, ni aux photos, ni à la localisation, ni
aux contacts (relevé refait en I7, zéro appel dans chaque famille). **Une clé
déclarée sans usage réel est un motif de rejet**, au même titre qu'une clé
manquante. La lecture à voix haute emploie `AVSpeechSynthesizer`, qui parle et
n'écoute pas : elle ne demande aucune autorisation.

Le nom affiché écrit `Over'learn`, avec un « l » minuscule : c'est l'orthographe
du corpus en base (`schools.page.title`, `signup.closed.body`…), pas une faute.
Si la fiche App Store doit porter `Over'Learn`, c'est le corpus qu'il faut
changer d'abord, pas l'application seule — sinon les deux se contrediront sous
les yeux du parent.

## 2. Les étiquettes de confidentialité, mot pour mot

Le manifeste `apps/ios/Overlearn/PrivacyInfo.xcprivacy` a été relu en I6 contre
ce que l'application fait vraiment, et complété. Apple compare les deux : une
étiquette plus pauvre que le manifeste fait refuser la soumission.

**Suivi (« Tracking ») : non.** Aucun analytics, aucune publicité, aucun
traceur, aucun SDK qui appelle un serveur qui n'est pas le nôtre. Donc aucune
invite ATT : nous ne suivons personne, il n'y a rien à demander.

**Données collectées** — toutes « liées à l'utilisateur », toutes à l'usage
« fonctionnement de l'application », aucune au suivi ni à la publicité :

| Catégorie Apple              | Ce que c'est chez nous                                                                                                                        |
| ---------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------- |
| Contact Info → Email Address | l'adresse du **parent**, pour son compte                                                                                                      |
| Contact Info → Name          | le **prénom** de l'enfant (rien d'autre : règle du projet)                                                                                    |
| Identifiers → User ID        | l'identifiant du compte, fabriqué par nous mais lié                                                                                           |
| Other Data                   | le **niveau scolaire**, le **travail** de l'enfant (réponses, avancement de lecture, badges) et ses **réglages** (avatar, confort de lecture) |

Trois choix sont à tenir devant la revue, et ils sont assumés :

1. **« Product Interaction » reste absent.** Un exercice réglé est le travail de
   l'enfant, pas une statistique de navigation. Nous n'enregistrons aucun
   déplacement, aucun appui, aucune durée de session pour elle-même.
2. **Le travail de l'enfant est déclaré en « Other Data »**, et non omis :
   garder une donnée sur un serveur au-delà de la requête, c'est la collecter au
   sens d'Apple, même quand elle sert seulement à afficher une progression.
3. **Aucune donnée n'est déclarée « utilisée pour personnaliser la publicité »**,
   parce qu'il n'y a pas de publicité.

**API à raison requise**, vérifiées une par une le 2026-12-09 :

- `UserDefaults` → raison **CA92.1** (réglages de l'application elle-même). Lu
  et écrit par `OverlearnConfig`, `ThemeStore`, `TranslationStore` et
  `TestBackend` (ces deux derniers en DEBUG seulement). La session Supabase et
  les drapeaux d'appareil sont dans le **Trousseau**, jamais là — vérifié dans
  `AuthGateway` et `DeviceFlags`.
- Temps depuis le démarrage → raison **35F9.1** (mesurer un temps écoulé).
  `mach_continuous_time()` et le sysctl `kern.boottime`, lus par `DeviceFlags`
  pour que la fenêtre de trente minutes de l'espace parent ne se rouvre pas
  après un redémarrage. La valeur ne quitte pas l'appareil.

Les trois autres catégories (horodatage de fichier, espace disque, clavier
actif) sont **absentes du code** : vérifié par recherche sur tout `apps/ios`.

## 3. La classification par âge

L'application est destinée à des **enfants de 6 à 18 ans** et ne contient ni
violence, ni thème sensible, ni contenu généré par les utilisateurs, ni chat, ni
achat intégré visible par l'enfant, ni lien vers un navigateur depuis l'espace
enfant. Le questionnaire d'Apple devrait donc donner **4+**.

Mais une décision commerciale se cache derrière, et elle n'est pas technique :

- **Rejoindre la catégorie « Kids » ?** Elle impose des règles plus dures
  (aucun lien sortant sans barrière parentale, aucune collecte à des fins de
  publicité — ce que nous respectons déjà) et place l'application dans une
  vitrine à part. Elle impose aussi de déclarer une tranche d'âge (5 et moins,
  6–8, 9–11), ce qui cadre mal avec un produit du CP à la Terminale.
- **Ne pas la rejoindre** laisse l'application dans « Éducation », sans tranche
  d'âge imposée, avec un classement 4+.

Recommandation : **« Éducation », 4+, hors catégorie « Kids »**, parce que le
produit sert aussi des lycéens et que la tranche d'âge « Kids » les exclurait de
la vitrine. C'est une recommandation, pas une décision : elle appartient à
Ibrahima.

Le verrou parental existe déjà et tient (ADR 0050) : l'espace parent demande un
code, la fenêtre ouverte dure trente minutes, et un redémarrage la referme.
C'est ce qu'Apple attend d'une application qui montre des réglages de compte à
côté d'un enfant.

## 4. Le détail des six lignes du § 0

Chacune bloque la soumission, et **aucun agent ne peut la lever**. Ce qui suit
explique pourquoi, pour celui qui veut la raison avant d'agir.

### a. Les textes légaux, validés

La base porte des CGU et une politique de confidentialité (`legal_documents`,
version acceptée et horodatée au consentement). La fiche App Store exige une
**URL publique de politique de confidentialité**. Deux questions, pour Ibrahima :

- l'URL définitive (le site Vercel est-il en ligne à l'adresse finale ?) ;
- le texte a-t-il été relu par quelqu'un qui engage la société, sachant qu'il
  parle de données de mineurs et sera lu par la revue d'Apple ?

### b. Un compte de démonstration pour la revue d'Apple

Apple refuse une application dont le contenu est derrière une connexion sans
compte d'essai. Il faut donc, dans l'environnement que l'application interroge :

- un compte parent **dédié à la revue**, avec son mot de passe ;
- au moins un profil enfant, à un niveau où du contenu est **publié** ;
- un abonnement actif ou un accès ouvert sur ce compte, sinon le relecteur verra
  le mur d'abonnement et jugera l'application vide.

Le mot de passe est **choisi et tapé par Ibrahima** : la règle du projet interdit
à tout agent de le connaître, de le lire ou de l'écrire quelque part, même
temporairement, même hors du dépôt.

### b bis. Dire à Apple que l'administration existe

Depuis l'ADR 0092, l'application contient un espace réservé à l'équipe, derrière
un rôle posé en base et un second facteur. Une famille n'en voit rien, et c'est
justement pourquoi il faut l'écrire dans les **notes de revue** : Apple refuse une
fonction cachée qu'on ne lui a pas signalée. La même phrase sert aux
**instructions d'accès** de Google Play.

Donner ou non au relecteur un compte d'équipe de démonstration est une décision
d'Ibrahima : ce compte verrait les brouillons et, selon son rôle, des familles.

### c. Du contenu publié aux niveaux annoncés

Si la fiche dit « du CP à la Terminale » et que seuls deux niveaux portent des
exercices publiés, la revue le verra. C'est le travail d'Aïda depuis l'admin, et
il faut savoir **avant** la soumission quels niveaux sont servis — c'est aussi
ce qui décide du texte de la fiche.

### d. L'icône, les captures et le texte de la fiche

- **Icône** : **faite**. Le dessin d'Aïda est engendré par le paquet `brand`
  depuis la charte v2 et posé dans `AppIcon.appiconset` (ADR 0088) ; App Store
  Connect la prend dans le binaire, il n'y a rien à téléverser à part.
- **Captures** : au format de chaque taille d'appareil demandée par Apple. Les
  captures d'I5 et d'I6 (`docs/screens/ios/`) montrent les écrans réels et
  peuvent servir de base, mais elles sont faites pour la revue de code, pas pour
  une vitrine : pas de cadre, pas de légende.
- **Texte** : nom (30 caractères), sous-titre (30), description, mots-clés,
  texte de nouveauté. Aucune de ces lignes n'est dans la base : ce n'est pas de
  l'interface, c'est du marketing, et il n'y a donc rien à y lire.

### e. Le compte Apple Developer et la signature

`DEVELOPMENT_TEAM` est vide, et c'est voulu. L'inscription, les certificats, les
profils et l'envoi se font au clavier d'Ibrahima (ADR 0054). Rien, dans ce
dépôt, n'a besoin d'être changé pour cela — il suffit de remplir cette ligne
dans `Config/Local.xcconfig`, qui n'est pas suivi par git.

## 5. Ce qui reste ouvert côté technique, et qui n'attend personne

- ~~**Pas de message « hors ligne » propre.**~~ **Refermé le 2026-12-10.** La
  clé `error.offline` est posée par la migration
  `20261210020000_ui_strings_english_parity_and_offline.sql`, en français
  (« Pas de connexion pour l'instant. ») et en anglais (« No connection right
  now. »). Ce sont des valeurs INITIALES : Aïda tranche le texte final depuis
  l'administration, sans migration et sans déploiement. Le texte n'adresse
  personne — la clé paraît en mode parent ET en mode enfant, où « vous » et
  « tu » seraient tous deux déplacés ; une consigne adressée demanderait deux
  clés, une par mode, et c'est une décision de produit. L'application l'affiche
  sans changement de code, et la clé a quitté `OverlearnErrorKeys.awaited`.
  **Il reste à l'afficher sur le site** : personne ne lit encore l'indicateur
  `degraded` de `packages/i18n/src/load.ts`.
- **Pas de barre d'onglets.** Le web a quatre onglets ; iOS navigue par l'accueil
  (`docs/ios/parite.md`, ligne 454). Écart assumé, écrit là-bas.
- **`children_for_device` ne rend pas l'avatar** : les cartes de l'espace parent
  montrent un rond coloré (PR J, `docs/ios/logique-a-deplacer.md`).

## 6. Le mode d'emploi, dans l'ordre

Écrit pour être suivi un soir de fatigue, par quelqu'un qui ne l'a jamais fait.
Chaque étape dit **ce qu'on voit à l'écran quand elle a réussi** : si ce n'est
pas ce qui s'affiche, ne pas continuer — l'étape suivante échouerait plus loin,
avec un message qui ne parlerait plus de la vraie cause.

Compter une demi-heure sans l'attente du téléversement, et prévoir que la
première archive signée demande deux ou trois minutes de plus pendant qu'Xcode
fabrique les certificats.

### Étape 1 — Brancher le compte dans Xcode

Xcode → menu **Xcode** → **Settings…** → onglet **Accounts** → le **+** en bas
à gauche → **Apple ID** → l'identifiant et le mot de passe, tapés par toi.

> **Réussi quand** : la colonne de gauche montre ton Apple ID, et la droite une
> ligne d'équipe avec un rôle (« Account Holder » si le compte est à toi).

Relever le **Team ID** : même fenêtre, la ligne d'équipe, colonne de droite —
dix caractères, chiffres et majuscules.

### Étape 2 — Écrire le Team ID dans le projet

Créer (ou ouvrir) `apps/ios/Config/Local.xcconfig`, qui n'est **pas** suivi par
git, et y mettre la ligne :

```
DEVELOPMENT_TEAM = XXXXXXXXXX
```

> **Réussi quand** : `bash scripts/ios-archive.sh` affiche
> « → Team ID trouvé : archive signée » au lieu de « aucun Team ID ».

### Étape 3 — Créer l'identifiant d'application

appstoreconnect.apple.com → **Certificates, Identifiers & Profiles** →
**Identifiers** → **+** → **App IDs** → **App** → description libre
(« Over'Learn famille »), **Bundle ID : Explicit** →
`fr.overlearn.famille` → **ne cocher aucune capacité** (l'accès au Trousseau
n'en est pas une) → **Continue** → **Register**.

> **Réussi quand** : la liste des Identifiers contient `fr.overlearn.famille`.

L'identifiant **ne se change pas** après le premier téléversement. Le vérifier
avant de valider vaut mieux qu'un second compte plus tard.

### Étape 4 — Créer la fiche

App Store Connect → **Apps** → **+** → **New App** :

| Champ            | Quoi mettre                                               |
| ---------------- | --------------------------------------------------------- |
| Platforms        | iOS                                                       |
| Name             | le nom public (30 caractères — voir § 1 sur `Over'learn`) |
| Primary Language | Français (France)                                         |
| Bundle ID        | `fr.overlearn.famille`, choisi dans la liste              |
| SKU              | un code à toi, jamais montré (`overlearn-famille-ios`)    |
| User Access      | Full Access                                               |

> **Réussi quand** : la page de l'app s'ouvre sur « 1.0 Prepare for Submission »,
> avec un bandeau jaune qui liste ce qui manque. Ce bandeau est normal : la
> fiche se remplit après l'envoi du binaire.

### Étape 5 — Archiver

Depuis la racine du dépôt :

```bash
bash scripts/ios-archive.sh
```

> **Réussi quand** : la dernière ligne utile est `** ARCHIVE SUCCEEDED **`, puis
> le chemin de l'archive, nommée `Overlearn-<version>-<build>.xcarchive`.

Si ça échoue sur la signature, la cause est presque toujours l'étape 1 ou 3 :
Xcode ne fabrique un profil que pour un identifiant qui existe déjà chez Apple.

### Étape 6 — Envoyer

Xcode → menu **Window** → **Organizer** → onglet **Archives** → sélectionner
l'archive → **Distribute App** → **App Store Connect** → **Upload** →
laisser les trois cases cochées (symboles, gestion de version, Bitcode absent de
toute façon) → **Next** → **Automatically manage signing** → **Upload**.

> **Réussi quand** : la fenêtre affiche « Upload Successful ». Puis, dix à
> trente minutes plus tard, un courriel d'Apple ou la ligne du build qui passe
> de « Processing » à une version prête dans **TestFlight**.

Un build refusé à ce moment l'est pour une raison écrite dans le courriel. Le
cas le plus probable ici est **un numéro de build déjà utilisé** — et il
n'arrive pas si l'archive passe par le script, qui le calcule. L'autre motif
classique, **l'icône d'application manquante**, ne s'applique plus : le
1024 × 1024 qu'Apple exige est dans le catalogue depuis l'ADR 0088, et la
barrière `scripts/check-ios-icone.mjs` empêche qu'il en sorte.

### Étape 7 — Répondre aux questions de conformité à l'export

À la première soumission, App Store Connect demande si l'application emploie du
chiffrement.

- « Does your app use encryption? » → **Oui**, l'app parle en HTTPS.
- « Does your app qualify for any of the exemptions? » → **Oui** : seul le
  chiffrement standard d'Apple (HTTPS/TLS) est employé, et aucun chiffrement
  propre n'est implémenté.

C'est exactement ce que dit déjà l'`Info.plist` avec
`ITSAppUsesNonExemptEncryption = false`, posé en I1. Les deux doivent rester
d'accord : si la réponse devait changer, c'est la clé qu'il faudrait changer
d'abord.

> **Réussi quand** : la question ne revient plus à chaque build.

### Étape 8 — Le groupe TestFlight interne

TestFlight → **Internal Testing** → **+** à côté de « Groups » → nom du groupe
(« Famille », « Aïda et moi ») → cocher **Enable automatic distribution** →
ajouter les testeurs par leur adresse (ce sont des utilisateurs App Store
Connect, donc **invités par toi**) → sélectionner le build.

> **Réussi quand** : chaque testeur reçoit un courriel « You're invited to test »
> et voit l'application dans TestFlight sur son appareil.

Un test **interne** ne passe par aucune revue d'Apple : c'est la voie rapide
pour faire essayer l'application à Aïda. Un test **externe**, lui, demande une
revue, plus légère que celle de la vente mais réelle.

### Étape 9 — Remplir la fiche, et seulement alors soumettre

Captures (§ 7), description, mots-clés, URL de confidentialité (décision 1),
compte de démonstration (décision 2), classification d'âge (décision 4),
étiquettes de confidentialité (§ 2, à recopier mot pour mot).

> **Réussi quand** : le bouton **Add for Review** devient actif. Tant qu'il est
> gris, le bandeau jaune dit exactement ce qui manque.

## 7. Les captures de la fiche

Apple exige au moins une capture par taille d'écran que l'application prend en
charge. Over'Learn tourne sur iPhone **et** iPad (`TARGETED_DEVICE_FAMILY: 1,2`,
ADR 0047), donc **les deux jeux sont obligatoires** — l'oublier bloque la
soumission au dernier moment.

| Appareil de référence | Taille exigée | Simulateur à employer |
| --------------------- | ------------- | --------------------- |
| iPhone 6,9 pouces     | 1320 × 2868   | iPhone 17 Pro Max     |
| iPad 13 pouces        | 2064 × 2752   | iPad Pro 13-inch (M5) |

Les captures sont prises par `scripts/ios-captures.sh`, qui lance le parcours
sur le faux client (aucune donnée d'enfant réelle) en clair **et** en sombre.
Celles d'I7 sont dans `docs/screens/ios/i7-store/`.

Apple accepte un fond et un cadre ajoutés, mais pas une capture qui montre autre
chose que l'application. Les nôtres sont brutes : c'est ce qui se voit à
l'écran.

## 8. Les clés d'usage, contrôlées dans les deux sens

Une clé `NS…UsageDescription` **déclarée sans usage réel** fait rejeter
l'application ; une clé **manquante** aussi — et dans ce second cas l'app ne se
contente pas d'être rejetée, elle plante à l'appel. Le contrôle ne vaut donc que
fait dans les deux sens.

**Sens 1 — chaque clé déclarée a-t-elle un appel ?** `Info.plist` ne déclare
**aucune** clé d'usage. Rien à justifier, donc rien qui puisse être de trop.

**Sens 2 — chaque API qui exige une clé est-elle appelée ?** Dix-huit familles
passées au peigne sur tout `apps/ios` :

| Clé exigée par…                            | Appels trouvés |
| ------------------------------------------ | -------------- |
| Caméra, photothèque (lecture et ajout)     | 0              |
| Micro                                      | 0              |
| Localisation                               | 0              |
| Contacts, calendriers, rappels             | 0              |
| Mouvement, santé                           | 0              |
| Bluetooth, réseau local, NFC               | 0              |
| Face ID / Touch ID (`LocalAuthentication`) | 0              |
| Siri, bibliothèque musicale                | 0              |
| Reconnaissance vocale                      | 0              |
| Suivi publicitaire (ATT)                   | 0              |

Deux correspondances ont été levées à la main, et elles méritent d'être dites
parce qu'un relevé automatique sans vérification les aurait comptées :
`Issue.record()` dans une dépendance récupérée (`.build/checkouts`, pas notre
code) n'est pas un enregistrement audio, et « Bonjour » dans
`ChildHomeView.swift` est la salutation d'un enfant, pas le protocole d'Apple.

**Conclusion : zéro exigée, zéro déclarée.** Les deux colonnes se répondent.

Le seul cas limite est la **lecture à voix haute**. `SpeechReader` emploie
`AVSpeechSynthesizer` : il PARLE. Ni micro, ni autorisation, ni clé — la
confusion avec `SFSpeechRecognizer`, qui écoute et qui exige
`NSSpeechRecognitionUsageDescription`, est fréquente, et c'est pourquoi elle est
écrite ici plutôt que redécouverte au dépôt.

## 9. L'iPad, regardé comme le ferait un relecteur

`TARGETED_DEVICE_FAMILY: '1,2'` (ADR 0047) n'est pas une case à cocher : un
relecteur d'Apple ouvrira l'application sur iPad, et « application
manifestement non pensée pour l'iPad » est un motif de rejet courant. Les
captures du 13 pouces ont donc été regardées une par une, et pas seulement
comptées.

**Verdict : la mise en page tient.** Ce n'est pas un iPhone étiré.

| Ce qu'on redoute sur une grande dalle | Ce que montrent les captures                                                    |
| ------------------------------------- | ------------------------------------------------------------------------------- |
| Une colonne de texte large de l'écran | ~375 pt de contenu, soit **50 caractères** par ligne — sous les 65 de la charte |
| Des cartes étirées                    | Cartes et boutons à la largeur de la colonne, centrés                           |
| Un bouton perdu au milieu d'un vide   | Un seul accent corail, au même endroit que sur iPhone                           |
| Un lecteur à 140 caractères           | Le lecteur est la capture `fiche-5` : deux paragraphes, lignes courtes          |

Ce n'est pas un hasard : `ChildScaffold` borne la colonne à
`OverLearnComponent.childMeasure` (26 rem, soit 416 pt) et la centre, et les
écrans du parent font de même avec `formMeasure`. Le token le disait déjà —
« borner la colonne du mode enfant pour que l'écran large reste la maquette
téléphone centrée ».

**La réserve, dite plutôt que tue.** Sur 13 pouces, le tiers bas de l'écran est
vide quand le contenu est court, et la colonne reste large d'un téléphone. C'est
lisible et cohérent, mais c'est sobre : une fiche App Store faite de ces
captures montrera beaucoup de fond. Deux façons d'y répondre, et ce sont des
choix de mise en page, pas des défauts :

- laisser ainsi, ce qui est défendable pour une application de lecture destinée
  à des enfants dys — la colonne étroite EST la fonctionnalité ;
- centrer verticalement le contenu court sur grand écran, ce qui se décide avec
  Aïda et se fait en une passe, hors I7.

Aucune de ces deux options ne bloque le dépôt. Elles sont écrites ici pour que
le choix soit fait avant la fiche, et non découvert dessus.
