# Ce que le dépôt sur l'App Store demandera (préparé en I6)

Ce fichier rassemble tout ce qui peut être préparé **sans toucher à App Store
Connect**, et il nomme ce qui ne peut pas l'être. Il est écrit en I6 pour que I7
soit une saisie et une signature, pas une enquête.

**Rien ici n'a été branché chez Apple.** Aucun compte ouvert, aucune fiche
créée, aucun certificat demandé : l'ADR 0054 réserve le clavier d'App Store
Connect à Ibrahima, et le CLAUDE.md du projet réserve tout branchement chez un
tiers à son accord écrit. Un ADR enregistre une décision, il ne la prend pas.

## 0. Ce qui n'attend que toi — six lignes

Rien ci-dessous ne peut être fait par un agent. Tout le reste de ce fichier
n'est qu'explication.

1. **Ouvrir le compte Apple Developer** et remplir `DEVELOPMENT_TEAM` dans
   `apps/ios/Config/Local.xcconfig` (fichier non suivi par git).
2. **Valider les textes légaux** (CGU, confidentialité) et donner leur **URL
   publique** : la fiche App Store l'exige, et le texte parle de données de
   mineurs.
3. **Créer le compte parent de la revue d'Apple** : son mot de passe, un profil
   enfant à un niveau où du contenu est publié, et un accès ouvert (sinon le
   relecteur voit le mur d'abonnement). Le mot de passe est tapé par toi seul.
4. **Trancher la classification d'âge** : ma recommandation est
   « Éducation, 4+, hors catégorie Kids », parce que « Kids » impose une tranche
   d'âge qui exclurait les lycéens (§ 3).
5. **Demander l'icône à Aïda**, et lui demander **à quels niveaux du contenu est
   publié** : la fiche ne peut pas annoncer « du CP à la Terminale » si deux
   niveaux seulement sont servis.
6. **Écrire le texte de la fiche** : nom (30 caractères), sous-titre (30),
   description, mots-clés. Ce n'est pas de l'interface, donc rien à lire en
   base.

Une septième ligne, pour Aïda seule et sans rapport avec Apple : la clé
`error.offline` manque dans `ui_strings` (§ 5).

## 1. Ce que l'application dit d'elle-même, vérifié dans le code

| Élément             | Valeur                                           | Où elle vit                                                      |
| ------------------- | ------------------------------------------------ | ---------------------------------------------------------------- |
| Identifiant         | `fr.overlearn.famille`                           | `apps/ios/Config/Overlearn.xcconfig:71`                          |
| Nom affiché         | `Over'learn`                                     | `apps/ios/Overlearn/Info.plist`                                  |
| Version             | `0.1.0` (build `1`)                              | `apps/ios/Overlearn/Info.plist`                                  |
| Cible               | iOS / iPadOS 17                                  | `apps/ios/project.yml` (ADR 0046)                                |
| Appareils           | iPhone **et** iPad                               | `TARGETED_DEVICE_FAMILY: '1,2'` (ADR 0047)                       |
| Chiffrement         | exempt (`ITSAppUsesNonExemptEncryption = false`) | `Info.plist`                                                     |
| Équipe de signature | **vide**                                         | `Overlearn.xcconfig:67` — c'est Ibrahima qui la remplit          |
| Icône d'application | **absente**                                      | `ASSETCATALOG_COMPILER_APPICON_NAME: ''` — dessin d'Aïda attendu |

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

### c. Du contenu publié aux niveaux annoncés

Si la fiche dit « du CP à la Terminale » et que seuls deux niveaux portent des
exercices publiés, la revue le verra. C'est le travail d'Aïda depuis l'admin, et
il faut savoir **avant** la soumission quels niveaux sont servis — c'est aussi
ce qui décide du texte de la fiche.

### d. L'icône, les captures et le texte de la fiche

- **Icône** : un dessin d'Aïda. Le réglage est volontairement vide aujourd'hui.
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

- **Pas de message « hors ligne » propre.** Une panne de réseau tombe
  aujourd'hui sur `error.generic` (« Quelque chose n'a pas fonctionné.
  Réessayez. ») : c'est vrai, mais ça ne dit pas à l'enfant de vérifier sa
  connexion. La clé manque dans `ui_strings`, et seule la base peut l'ajouter —
  donc Aïda l'écrit, le workflow de déploiement la publie, et l'application la
  lira sans changement de code une fois la clé en place. Proposition de clé :
  `error.offline`.
- **Pas de barre d'onglets.** Le web a quatre onglets ; iOS navigue par l'accueil
  (`docs/ios/parite.md`, ligne 454). Écart assumé, écrit là-bas.
- **`children_for_device` ne rend pas l'avatar** : les cartes de l'espace parent
  montrent un rond coloré (PR J, `docs/ios/logique-a-deplacer.md`).
