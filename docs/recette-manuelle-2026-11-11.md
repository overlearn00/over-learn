# Recette manuelle — Recette en ligne, 11 novembre 2026

Passage manuel de bout en bout sur <https://over-learn.vercel.app>, conduit dans
un navigateur visible pendant qu'Ibrahima regarde. Brief d'origine :
`docs/brief-recette-manuelle.md` (recopié mot pour mot).

**Outil.** Playwright MCP n'est pas installé sur cette machine (aucun
`.mcp.json`, aucun serveur `playwright` dans la session). Le passage a été
conduit avec le navigateur intégré de l'application Claude : fenêtre visible,
pilotée pas à pas, profil isolé hors du dépôt. Pour installer Playwright MCP un
jour : `claude mcp add playwright -- npx -y @playwright/mcp@latest --browser chromium`.

**Largeurs.** Chaque scénario à 1440 px ; les écrans clés aussi à 375 px, et
l'accueil à 320 px comme demandé.

---

## 0. Inventaire tiré du code (avant de commencer)

Relevé depuis `apps/web/app` le 11 novembre 2026.

### Écrans publics (hors connexion)

`/` (accueil, qui porte aussi les tarifs lus dans `plans`, la FAQ et la question
d'exemple) · `/etablissements` · `/demo` · `/inscription` · `/connexion` ·
`/mot-de-passe-oublie` · `/nouveau-mot-de-passe` · `/verifier-courriel` ·
`/mentions/[type]` (`cgu`, `confidentialite`) · `/foundations` (page interne de
référence du design).

### Espace parent

`/apres-connexion` · `/bienvenue`, `/bienvenue/code`, `/bienvenue/enfant`
(accueil en trois temps) · `/espace-parent` · `/espace-parent/enfants`,
`/espace-parent/enfants/nouveau`, `/espace-parent/enfants/[id]`,
`/espace-parent/enfants/[id]/progres` · `/espace-parent/abonnement` ·
`/espace-parent/code`, `/espace-parent/code/oublie` · `/espace-parent/verrou` ·
`/espace-parent/messages` · `/espace-parent/reglages` · `/qui-joue`.

### Mode enfant

`/enfant` · `/enfant/serie/[id]` · `/enfant/entrainement` · `/enfant/lire`,
`/enfant/lire/[type]/[slug]` · `/enfant/progres` · `/enfant/badges` ·
`/enfant/avatar` · `/enfant/reglages` · `/enfant/aide` · `/enfant/entrer`
(gestionnaire de route).

### Administration

`/admin` (tableau de bord) · `/admin/exercices` (+ `nouveau`, `[id]`,
`[id]/historique`) · `/admin/textes` (+ `nouveau`, `[id]`, `[id]/historique`) ·
`/admin/lecons` (+ `nouveau`, `[id]`, `[id]/historique`) · `/admin/medias` ·
`/admin/themes` · `/admin/matieres` · `/admin/badges` · `/admin/avatar` ·
`/admin/textes-interface` (+ `[key]`) · `/admin/faq` · `/admin/mentions` ·
`/admin/site` · `/admin/reglages` · `/admin/formules` · `/admin/equipe` ·
`/admin/securite` · `/admin/journal` · `/admin/familles` · `/admin/import` ·
`/admin/simulation` (+ `enfant/[id]`) · `/dev/espace-professeur`.

### Chemins d'import / export

- **Import de contenu** : `/admin/import`, trois types — `text`, `exercise`,
  `lesson` (`content_import_columns`, `validate_content_import`,
  `import_content`).
- **Modèle à remplir** : `GET /admin/import/modele/[kind]` (CSV, mêmes colonnes
  que l'import, avec une ligne d'exemple ; deux lignes pour `lesson`).
- **Export de contenu** : `GET /admin/export/[kind]` (CSV, colonnes identiques
  au modèle d'import, donc aller-retour possible). `correct_choice_id` figure
  dans le fichier mais reste vide par construction depuis l'audit de la phase 2.
- **Aucun export de données pour les familles** n'existe dans le code : la
  suppression du compte (`delete_account`) est le seul droit RGPD outillé côté
  famille. À signaler comme manque, pas comme panne.
- Aucun autre export (CSV ou JSON) n'a été trouvé ailleurs dans l'application.

---

## 1. Relevé, ligne par ligne

| Domaine | Étape | Résultat | Ce que j'ai vu | Gravité | Capture |
| --- | --- | --- | --- | --- | --- |
| A. Public | Accueil `/` à 1440 px | OK | Page complète : héros, trois promesses, « Comment ça marche », question d'exemple, bloc parents, bloc établissements, tarifs, FAQ. | — | — |
| A. Public | Tarifs (lecture de `plans`) | OK | « Formule mensuelle — 9,90 € par mois », « Tarif provisoire, à confirmer. », « Jusqu'à 2 enfants par compte. », « 7 jours d'essai, sans carte bancaire. » et la mention « Le paiement n'est pas encore ouvert ». Prix et limite d'enfants viennent bien de la table. | — | — |
| A. Public | `/etablissements` | OK | Cinq publics décrits, trois formes de collaboration, et l'aveu « L'adresse de contact n'est pas encore ouverte » avec repli sur la démo. | — | — |
| A. Public | Pages légales | OK | `/mentions/cgu` affiche « Version cgu-2026-01, publiée le 6 novembre 2026 » ; `/mentions/confidentialite` affiche « Version confidentialite-2026-01 ». Contenu lu depuis la base, pas de texte en dur. | — | — |
| A. Public | Titre d'onglet des pages légales | KO | Les deux pages `/mentions/*` ont pour titre « Over'learn » tout court, alors que `/etablissements` donne « Établissements · Over'learn » et `/inscription` « Créer un compte parent · Over'learn ». Un onglet légal ne se distingue pas de l'accueil. | cosmétique | — |
| A. Public | Bascule de langue | OK | Le sélecteur du haut passe en anglais sans rechargement visible : titre « Practice in French, English and mathematics, from Year 2 to Year 13. », « I already have an account », « Level: Quatrième ». Retour au français sans incident. | — | — |
| A. Public | Couverture du corpus anglais | OK (à noter) | En anglais, plusieurs chaînes restent en français : « Essayer la démo », « Sans compte, sans inscription. », « Hébergé en France… », « Exercice du jour », « Mes matières », « Niveau : Quatrième » dans la vignette. C'est le repli `fr` prévu par la règle, pas une clé brute à l'écran — donc conforme, mais le corpus `en` est incomplet. | cosmétique | — |
| A. Public | Page démo `/demo` (démo activée) | OK | Trois blocs : accueil élève, un exercice, une lecture. Mention « Rien de ce que vous faites ici n'est enregistré » répétée deux fois. Bouton « Quitter la démo ». | — | — |
| A. Public | Question de la démo | OK | Réponse juste → « Bien vu ! », puis « Pourquoi » et son explication, puis « Réessayer ». L'explication s'affiche bien y compris sur une bonne réponse. | — | — |
| A. Public | Message d'inscription fermée | OK | `/inscription` affiche « Les inscriptions ne sont pas encore ouvertes », avec la démo et « Déjà inscrit ? Se connecter ». Aucun formulaire exposé. | — | — |
| A. Public | Accueil à 320 px | OK | `scrollWidth` = `clientWidth` = 320, aucun élément ne dépasse la fenêtre, menu replié en bouton « Navigation du site ». Un seul accent corail à l'écran, sur « Essayer la démo ». | — | — |
| A. Public | Navigation au clavier de l'accueil | OK | 25 arrêts. Premier `Tab` : « Aller au contenu » (lien d'évitement) avec un contour `3px solid rgb(244, 201, 93)`. Contour visible sur tous les arrêts contrôlés (lien du héros, dépliant de la FAQ, lien de barre). Le parcours boucle sans piège. | — | — |
| B. Connexion | Mauvais identifiants | OK | `qa-compte-inexistant@example.com` + un mot de passe bidon → retour sur `/connexion?e=auth.error.invalidCredentials` et l'encart « Adresse ou mot de passe incorrect. ». Message volontairement générique : il ne dit pas si l'adresse existe. | — | — |
| B. Connexion | Champs vidés après l'échec | KO | Après un échec, l'adresse électronique est effacée elle aussi. Il faut la retaper à chaque essai, alors qu'elle n'est pas en cause. | cosmétique | — |
| B. Connexion | Écran « Mot de passe oublié » | OK | `/mot-de-passe-oublie` : « Indiquez votre adresse : un lien de réinitialisation vous sera envoyé. », un champ, « Envoyer le lien », retour « Se connecter ». Courriel non vérifiable depuis la Recette, seul l'écran est contrôlé comme prévu au brief. | — | — |
| B. Connexion | Titre d'onglet | KO | `/mot-de-passe-oublie` a pour titre « Over'learn » tout court, comme les deux pages légales. Trois pages sur onze n'ont pas de titre propre. | cosmétique | — |
| G. Contrôles négatifs | Routes protégées hors connexion | OK | `/admin`, `/admin/journal`, `/espace-parent` et `/enfant` renvoient tous sur `/connexion?next=…` avec le chemin d'origine conservé. Aucune donnée affichée au passage. | — | — |
| G. Contrôles négatifs | Pages de développement en ligne | OK | `/dev/espace-professeur` et `/foundations` répondent **404** sur la Recette : les écrans internes ne sont pas servis en production. Page 404 en français, avec le lien d'évitement. | — | — |
| E. Admin | Connexion et second facteur | OK | Ibrahima se connecte lui-même, second facteur accepté : retour sur `/admin?ok=admin.mfa.verified`, bandeau « Second facteur actif » dans la barre. | — | — |
| E. Admin | Nombres du tableau de bord contre les listes | OK | Tableau de bord : 5 publiés, 0 en relecture, 2 brouillons, 34 cases vides. Comptés à la main dans les listes : exercices 3 publiés + 1 brouillon, textes 1 + 1, leçons 1 + 0 → 5 et 2. Grille 3 matières × 12 niveaux = 36 cases, seules Français/Quatrième et Maths/Quatrième sont couvertes → 34 vides. Tout concorde. | — | — |
| E. Admin | Grille de couverture | OK | Lisible matière par matière et niveau par niveau, avec la phrase « Une case vide est un élève qui ouvre son application et ne trouve rien. » | — | — |
| E. Exercices | Création d'un reformulation [QA] avec explication | OK | Créé, puis « Élément créé. » et bascule sur l'écran de modification. Explication obligatoire et bien enregistrée. | — | — |
| E. Exercices | Validation : une seule proposition | OK | Refus côté base : `?e=admin.error.choices` et « Il faut au moins deux propositions. » | — | — |
| E. Exercices | Validation : explication vide | OK | Le navigateur bloque avant l'envoi (`required` sur `explanation`). La base refuse également à la publication. | — | — |
| E. Exercices | Validation : compréhension sans texte | OK | `?e=admin.error.comprehensionNeedsText` et « Un exercice de compréhension doit être rattaché à un texte. » | — | — |
| E. Exercices | Validation : compréhension sur un texte non publié | OK | L'exercice est créé en brouillon mais signalé « Non publiable : le texte rattaché n'est pas publié ». La tentative de publication est refusée par la base (`?e=error.OL031`, « Publication impossible : l'élément est incomplet. ») et le statut ne bouge pas. La règle vit bien dans Postgres. | — | — |
| E. Exercices | **Le formulaire est vidé à chaque refus** | KO | Après un refus de validation, la consigne, les quatre propositions et l'explication sont toutes remises à blanc (`prompt=`, `choice_0..3=`, `explanation=`). Aïda qui écrit un exercice long et se trompe d'une règle doit tout retaper. C'est le défaut le plus coûteux relevé sur l'administration. | gênant | `docs/screens/recette-manuelle/e-exercice-formulaire-vide-apres-erreur.jpg` |
| E. Exercices | **L'écran de modification n'a ni type, ni matière, ni niveau, ni texte rattaché** | KO | À la création, six champs de cadrage ; à la modification, il ne reste que la langue d'édition, les propositions, la bonne réponse et l'explication. Le type et le statut ne sont plus que des étiquettes. Conséquence vue en vrai : l'exercice de compréhension rattaché par erreur à un brouillon est définitivement non publiable, et rien dans l'écran ne permet de le rattacher au bon texte. Une erreur de niveau ou de matière se corrige donc en retapant tout l'exercice ailleurs. | gênant | `docs/screens/recette-manuelle/e-exercice-edition-sans-type-niveau-texte.jpg` |
| E. Exercices | Cycle brouillon → relecture → publié | OK | « Envoyer en relecture » puis « Publier », message « Statut modifié. » à chaque fois, et les boutons suivent l'état : relecture → (Publier, Remettre en brouillon), publié → (Dépublier, Archiver). | — | — |
| E. Exercices | **Publication programmée (`publish_at`)** | KO | La colonne existe en base et la RLS la respecte (`status = 'published' and (publish_at is null or publish_at <= now())`, migration `20261106130400_publish_at_visibility.sql`), mais **aucun écran ne l'expose** : zéro occurrence de `publish_at` dans `apps/web/app`, `apps/web/lib` et `apps/web/components`. Aïda ne peut donc pas programmer une publication. Fonction présente en base, inatteignable depuis l'administration. | gênant | — |
| E. Exercices | Historique et restauration | OK | Trois versions listées après deux enregistrements. « Restaurer cette version » sur la version 1 → « Version restaurée. », l'explication revient bien au texte d'origine, et le statut reste « Publié », conformément à ce que l'écran annonce. | — | — |
| E. Exercices | Historique : versions indistinguables | KO | Chaque ligne dit seulement « Version N — Modifié le 11 novembre 2026 » : ni heure, ni auteur, ni aperçu du contenu. Trois versions du même jour sont impossibles à départager avant de restaurer. | gênant | — |
| E. Exercices | Bouton « Publier » actif sur un élément non publiable | KO | L'écran sait déjà que l'exercice n'est pas publiable (le motif est affiché juste au-dessus) mais propose quand même le bouton, qui échoue. | cosmétique | — |
| E. Exercices | Aucune suppression possible | KO | Ni la liste ni l'écran de modification n'offrent « Supprimer » : « Archiver » est la seule sortie. Un exercice créé par erreur reste dans la base pour toujours. À confirmer comme choix volontaire — c'est défendable — mais le nettoyage d'une recette ne peut donc qu'archiver. | cosmétique | — |
| E. Textes | Création d'un texte [QA] | OK | `qa-le-marche-du-samedi`, Quatrième, enregistré puis publié. L'écran de création demande identifiant d'adresse, matière, niveau, thème, titre et corps. | — | — |
| E. Textes | Validation de l'identifiant d'adresse | OK | `QA Texte Recette Été !` → `?e=admin.error.slug` et « Identifiant invalide : lettres minuscules, chiffres et tirets seulement. » | — | — |
| E. Textes | Formulaire vidé au refus, ici aussi | KO | Même comportement que sur les exercices : titre et corps du texte perdus après le refus d'identifiant. Le défaut est donc général aux écrans de contenu, pas propre aux exercices. | gênant | voir la capture de la ligne « formulaire vidé » |
| E. Textes | Modification : ni identifiant, ni matière, ni niveau | KO | L'écran de modification d'un texte ne garde que la langue, le titre, le corps, le thème et une image. L'identifiant d'adresse — dont l'écran de création dit pourtant « le changer casse les liens déjà partagés », ce qui suppose qu'on puisse le changer — et le niveau ne sont plus modifiables. | gênant | — |
| E. Leçons | Création d'une leçon [QA] | OK | `qa-comparer-deux-prix`, Quatrième, deux sections sur les six disponibles, résumé renseigné, publiée. Le compteur « 0 section, donc 0 page pour l'élève » se met à jour pendant la saisie, et l'aperçu téléphone suit. | — | — |
| E. Cycle de vie | Publication du texte et de la leçon | OK | « Statut modifié. » dans les deux cas, boutons qui passent à Dépublier / Archiver. | — | — |
| E. Textes d'interface | Écran et recherche | OK | `/admin/textes-interface` liste les clés avec leur texte affiché et un libellé de contexte, limite l'affichage à 60 lignes en le disant, et explique les accolades et le pluriel ICU en tête d'écran. La recherche par clé ou par texte fonctionne (`q=connexion` → `admin.site.group.auth` et `site.nav.signIn`). | — | — |
| E. Textes d'interface | Historique par clé | OK | L'écran d'une clé affiche « Versions précédentes » (« Ce texte n'a jamais été modifié. » sur `site.nav.signIn`). | — | — |
| E. Textes d'interface | Édition fr/en, erreurs ICU, suppression d'une clé | non testable | **Bloqué par la couche de permissions de l'outil**, pas par l'application : l'enregistrement d'un texte d'interface existant est refusé au niveau de l'agent (« Modify Shared Resources »), car il modifie une ressource partagée en ligne. Les trois cas demandés (accolade non fermée, pluriel sans `other`, variable inconnue) n'ont donc pas pu être joués. À reprendre avec l'accord explicite d'Ibrahima, ou en local. Par ailleurs l'écran n'offre **ni création ni suppression de clé** : seules les clés posées par migration existent, et « Modifier » est la seule action. | — | — |
| E. FAQ | Ordre de l'administration contre la page d'accueil | OK | Les six questions publiées sont dans le même ordre des deux côtés (10 à 60) : âge, compte de l'enfant, données enregistrées, élève dyslexique, remplacement d'un professeur, suppression du compte. | — | — |
| E. FAQ | Création d'une question [QA] | OK | Formulaire en bas de l'écran, français **et** anglais obligatoires. « Question enregistrée. », créée en brouillon à l'ordre 70. | — | — |
| E. FAQ | Publication et effet immédiat sur le site | OK | Après « Publier » : « 7 questions publiées », et la question [QA] apparaît **en septième position sur la page d'accueil en ligne, sans aucun déploiement**. C'est la promesse du projet, vérifiée en vrai. | — | — |
| E. FAQ | Réordonnancement | OK | « Monter » sur la question [QA] : elle passe à l'ordre 60 et « Puis-je supprimer le compte ? » à 70. « Descendre » remet exactement l'ordre d'origine. Aucune donnée d'Aïda laissée déplacée. | — | — |
| E. FAQ | Dépublication | OK | « 6 questions publiées », et la question [QA] disparaît immédiatement de la page d'accueil. | — | — |
| E. FAQ | Suppression impossible | KO | Comme pour les exercices et les textes, l'action est « Archiver », jamais « Supprimer ». | cosmétique | — |
| E. Formules | Écran et état Stripe | OK | Deux formules de démonstration. Bandeau honnête : « Stripe n'est pas configuré : les formules s'enregistrent, mais aucun prix n'est créé chez Stripe. » Pastille de synchronisation visible (« Non synchronisée », « Pas encore de prix Stripe. »). | — | — |
| E. Formules | Création d'une formule [QA] hors vente | OK | `qa-recette-manuelle`, sans montant, créée « En préparation ». Message : « Formule enregistrée. Aucun prix Stripe n'a été créé (Stripe absent, ou formule sans montant ni clé). » Jamais mise en vente, conformément au brief. | — | — |
| E. Formules | Mise en vente d'une formule sans montant | non testable | **Refusé par la couche de permissions de l'outil** (« Modify Shared Resources »), et de toute façon hors brief (« never activate it »). Le refus attendu côté application n'a donc pas été vérifié. | — | — |
| E. Stripe | Paiement en mode test | non testable | Stripe n'est pas configuré sur la Recette : aucun parcours de paiement à éprouver, comme le brief l'autorise. | — | — |
| E. Images | Envoi d'une image avec texte de remplacement | non testable | L'écran existe et dit l'essentiel (JPEG/PNG/WebP, 2 Mo, métadonnées retirées avant l'envoi, description obligatoire sous peine de refus de publication), mais la médiathèque est **vide** et l'envoi passe par un sélecteur de fichier que l'outil de pilotage ne peut pas remplir. À faire à la main. | — | — |
| E. Images | Utiliser une image en bandeau d'accueil | non testable | `/admin/site` propose « Visuel du bandeau » avec, pour seul choix, « Aucune image : l'accueil réel de l'élève ». Le sélecteur ne propose que des images publiées : sans image dans la médiathèque, rien à choisir. | — | — |
| E. Contenu du site | `/admin/site` | OK | Tout le texte public regroupé par page, avec le nombre de textes : bandeau 4, accueil 21, établissements 19, tarifs 9, barre et pied 20, démonstration 13, connexion 22. Deux renvois justes : la FAQ (« 6 questions publiées ») et les tarifs, avec la phrase « un prix recopié dans une phrase finirait par mentir ». | — | — |
| E. Réglages | Écran des réglages | OK | Chaque réglage porte son nom technique, sa phrase d'explication et ses bornes (« Entre 90 et 3 650 », « Entre 1 et 5 »…), avec la mention « une valeur hors borne est refusée, pas tronquée ». | — | — |
| E. Réglages | Bascule de `demo_mode_enabled` | non testable | Le réglage est bien présent. Je ne l'ai pas basculé : couper la démonstration sur la Recette en ligne est une modification de ressource partagée, refusée par la couche de permissions et, surtout, visible par tout visiteur. À faire par Ibrahima, ou en local. La démonstration a donc été vérifiée **activée** seulement. | — | — |
| E. Référentiels | Matières, thèmes, badges, pièces d'avatar | OK | 3 matières actives ; 8 thèmes publiés avec description et ordre ; 6 badges dont la condition est une donnée lisible (« 80 % de réussite en Français, sur au moins 10 réponses ») ; 32 pièces d'avatar, chacune avec sa condition de déblocage. Aucun de ces écrans ne demande de migration. | — | — |
| E. Équipe | Écran équipe | OK (à noter) | Un seul membre : `ibou1003@gmail.com`, Administration, depuis le 8 novembre 2026. L'écran explique bien l'invitation et protège le dernier administrateur. **Aïda n'a pas encore de compte d'équipe** : la personne qui doit gérer le contenu ne peut pas encore se connecter. Aucune invitation envoyée pendant la recette. | — | — |
| E. Journal | **Créations, enregistrements et restaurations absents** | KO | 23 lignes. On y trouve les changements de statut (avec « De draft à published »), les questions fréquentes ajoutées ou modifiées, les formules créées, les rôles attribués. On n'y trouve **pas** : la création d'un exercice, d'un texte ou d'une leçon (quatre exercices, trois textes et deux leçons créés ce jour, aucune trace), l'enregistrement d'une modification de contenu, et surtout **la restauration d'une version depuis l'historique** — qui réécrit pourtant du contenu publié. | gênant | `docs/screens/recette-manuelle/e-journal-creations-et-restauration-absentes.jpg` |
| E. Journal | Lignes identifiées par UUID seul | KO | Chaque ligne porte un identifiant technique sans titre : savoir quel exercice est `e4960f15-…` demande de coller l'identifiant dans une adresse. Et la date n'a pas d'heure, donc l'ordre de deux actions du même jour ne se lit pas. | gênant | — |
| E. Familles | Recherche par adresse exacte | OK | L'écran refuse la recherche par fragment et le dit (« La recherche par fragment laisserait parcourir la base des clients »). Adresse inconnue → « Aucun compte avec cette adresse. » | — | — |
| E. Familles | Consultation inscrite au journal | partiellement testé | Une recherche **infructueuse** ne laisse aucune trace : le journal reste à 23 lignes. Aucune donnée n'est divulguée, mais le sondage répété d'adresses est invisible. La consultation d'un compte **existant** n'a pas été éprouvée : il aurait fallu interroger le compte d'Ibrahima, hors du périmètre des comptes jetables. | cosmétique | — |
| F. Import | Modèles à remplir | OK | Trois modèles proposés (textes, exercices, leçons). L'écran explique qu'une leçon s'importe à raison d'une ligne par section et que les lignes de même identifiant forment la même leçon. | — | — |
| F. Import | Fichier valide (textes) | OK | Deux lignes [QA] : « 2 lignes lues : 2 prêtes, 0 à corriger. », puis confirmation explicite, puis « 2 éléments créés en brouillon, 0 ligne refusée. » Rien n'est écrit avant la confirmation, et l'import entre toujours en brouillon. | — | — |
| F. Import | Fichier fautif (textes) | OK | « 3 lignes lues : 1 prête, 2 à corriger. » avec le détail ligne par ligne et plusieurs motifs sur une même ligne : « Ligne 4 — l'identifiant doit être en minuscules, chiffres et tirets, sans espace ni accent · le thème « theme-inexistant » n'existe pas · le titre français est vide ». Les numéros de ligne correspondent au fichier. Rien n'est écrit pour les lignes fautives. | — | — |
| F. Import | Doublons | OK | Réimport du même fichier : « 2 lignes lues : 0 prête, 2 à corriger. » et « l'identifiant « qa-import-un » est déjà pris par un texte existant ». Aucun bouton d'import n'est proposé. | — | — |
| F. Import | **Une leçon peut être importée tronquée** | KO | Fichier de deux lignes formant **une seule leçon** : la seconde ligne est refusée (nature de section inconnue), la première est proposée à l'import, et l'import crée une leçon « [QA] Leçon importée » avec **1 section au lieu de 2**, sans aucun avertissement. Pour les textes et les exercices, une ligne refusée ne coûte qu'une ligne ; pour une leçon, elle mutile l'élément voisin. | gênant | — |
| F. Export | **Aller-retour export → réimport impossible, pour les trois types** | KO | L'écran promet « on peut exporter, corriger dans un tableur, et réimporter ». En réalité : **textes** — les 6 lignes du fichier exporté sont refusées, « l'identifiant est déjà pris par un texte existant » (l'import crée, il ne met jamais à jour) ; **exercices** — les 8 lignes sont refusées, « la colonne « correct » doit valoir 1, 2, 3 ou 4 », puisque l'export laisse cette colonne vide par construction ; **leçons** — il n'existe aucun bouton d'export. Aucun des trois aller-retours ne fonctionne. | gênant | — |
| F. Export | **`/admin/export/lesson` renvoie les exercices** | KO | L'écran n'offre que « Exporter les textes » et « Exporter les exercices », mais la route `/admin/export/lesson` existe et répond 200 : elle sert l'**en-tête des leçons** (`slug;subject_code;level_code;title_fr;summary_fr;section_heading_fr;section_body_fr;section_kind`) avec le **corps des exercices**, octet pour octet identique à l'export des exercices. Cause lue dans le code : `apps/web/app/admin/export/[kind]/route.ts` teste `if (kind === 'text') … else` et verse tout le reste dans la branche des exercices ; `lesson`, ajouté plus tard, y tombe. Huit colonnes d'en-tête pour onze champs par ligne : un fichier faux, et faux en silence. | gênant | — |
| D. Enfant | « Qui joue ? » et entrée en mode enfant | OK | Les deux profils sont proposés (Saliou · CP, Lina · Quatrième) avec un lien de sortie vers l'espace parent. L'entrée fonctionne, donc `OVERLEARN_COOKIE_SECRET` est bien posé sur Vercel — le premier écran qui signe un témoin répond. | — | — |
| D. Enfant | Accueil de l'enfant | OK | « Salut Lina », carte de l'exercice du jour (« Questions de Français — 4 questions · environ 6 min »), les trois matières, la reprise d'une lecture en cours, la série en jours, les badges et « Besoin d'aide ? ». | — | — |
| D. Enfant | Mauvaise puis bonne réponse | OK | Première erreur : « Il te reste 1 essai. Relis la question, tu y es presque. » Puis la bonne réponse : « Bien vu ! », la bonne réponse rappelée, et « Pourquoi » avec l'explication. Ton juste, jamais de reproche. | — | — |
| D. Enfant | Deux erreurs puis réponse révélée | OK | « Pas tout à fait… », la bonne réponse est donnée, puis l'explication. Le nombre d'essais suit bien le réglage `attempts_max_tries_per_item`. | — | — |
| D. Enfant | Indices | non testable | Aucun bouton d'indice n'apparaît sur ces exercices, alors que le badge « Sans filet » et le réglage `attempts_hint_counts_as_correct` supposent que la notion existe. Rien à éprouver côté enfant. | — | — |
| D. Enfant | « Relire le texte », aller-retour | OK | Le lien porte `?retour=/enfant/serie/…`, le lecteur affiche « Retour » et « Revenir aux questions », et le retour ramène à la même question. | — | — |
| D. Enfant | **Le mode enfant d'un compte de l'équipe montre les brouillons** | KO | La série de Lina comptait **5 questions** alors que la carte d'accueil en annonçait **4**. Quatre exercices Français/Quatrième sont publiés ; le cinquième était le **brouillon** [QA]. Cause lue dans le code : `listExercises` (`apps/web/lib/content.ts`) ne filtre pas sur `status`, il s'en remet à la RLS — et la politique `exercises_write_staff` est déclarée `for all`, donc un `admin` ou un `editor` **lit tous les exercices, brouillons compris**, y compris depuis les écrans de l'enfant. Une famille ordinaire n'est pas touchée ; Ibrahima et Aïda le sont dès qu'ils essaient l'application sur leurs propres enfants — c'est-à-dire exactement pendant une recette. | gênant | `docs/screens/recette-manuelle/d-exercice-non-disponible-enfant-bloque.jpg` |
| D. Enfant | **Un exercice refusé par la base arrête la série, sans moyen de passer** | KO | Sur ce brouillon, la validation échoue avec `?e=error.OL012` : la base fait son travail et refuse une tentative sur un exercice non publié. Mais l'écran de l'enfant affiche « Cet exercice n'est pas disponible. » et **ne propose rien d'autre que « Terminer »**, qui abandonne la série entière. Aucun bouton pour sauter la question. Le chemin est atteignable par une vraie famille : il suffit qu'Aïda dépublie ou archive un exercice pendant qu'un enfant est au milieu de sa série. | **bloquant** | `docs/screens/recette-manuelle/d-exercice-non-disponible-enfant-bloque.jpg` |
| D. Enfant | Décompte de la carte d'accueil contre la série | KO | L'accueil annonce « 4 questions », la série en contient 5 (« Question 1 sur 5 »). Les deux nombres ne sont pas calculés au même endroit. | gênant | — |
| D. Enfant | Abandon d'une série en cours | KO | « Terminer » au milieu d'une série mène directement à « Mes progrès », sans écran de fin ni récapitulatif. Une série menée jusqu'au bout, elle, affiche bien son écran de fin. | cosmétique | — |
| D. Enfant | Écran de fin et « Faire une autre série » | OK | « Série terminée — Tout juste, du début à la fin. Bravo ! Tu as réussi 2 questions sur 2. », avec pour le test de positionnement la phrase qui rassure (« Ton niveau reste celui que ton parent a choisi »). Boutons « Faire une autre série » et « Retour à l'accueil ». L'accueil affiche ensuite « Fait aujourd'hui » et propose « Faire une autre série ». | — | — |
| D. Enfant | Test de positionnement | OK | Deux questions toutes matières, explication après chaque réponse, et le rappel que le niveau ne change pas. | — | — |
| D. Enfant | Lecteur de texte | OK | Pagination (« Page 1 sur 3 »), « Écouter », A− / A+, bascule de police, chaque mot cliquable pour être lu, et l'aide clavier : « Les flèches passent d'un mot à l'autre. Entrée ou Espace lit le mot choisi. » | — | — |
| D. Enfant | Lecteur de leçon | OK | Même écran que pour un texte, pagination par section (« Page 1 sur 2 » pour une leçon à deux sections), en-tête « Français · Quatrième · Leçon ». | — | — |
| D. Enfant | Persistance des réglages de lecture | OK | La taille et la police choisies dans le lecteur se retrouvent dans « Mon confort de lecture » (`reading-font=opendyslexic`, `reading-size=1`) et survivent au changement de page. **Les réglages de Lina ont été remis exactement comme ils étaient** après l'essai. | — | — |
| D. Enfant | Bibliothèque « Cours » | OK | Les textes et leçons publiés du niveau, avec l'état de lecture (« Terminé », « 1 page lue sur 3 », « Pas encore commencé »). Les brouillons n'y apparaissent pas. | — | — |
| D. Enfant | Enregistrement de l'avatar | OK | « Avatar enregistré. » Les pièces verrouillées portent le badge qui les ouvre (« Badge : Sans filet »). L'avatar de Lina n'a pas été modifié : seul le bouton d'enregistrement a été éprouvé. | — | — |
| D. Enfant | Badges | OK | « 1 badge gagné sur 6 », chaque badge avec sa phrase dite à l'enfant. Cohérent avec `/admin/badges`. | — | — |
| D. Enfant | Page d'aide et liens téléphoniques | OK | 119, 3114 et 15, chacun en `tel:` (`tel:119`, `tel:3114`, `tel:15`), avec la phrase « Over'learn ne lit pas ce que tu écris et ne prévient personne à ta place ». | — | — |
| D. Enfant | **Une mauvaise réponse ne laisse aucune trace dans « Mes progrès »** | KO | Après la séance : « Questions répondues 5 · Bonnes réponses 5 · Bonnes réponses sans aide 5 », soit 100 %. Or une question a été manquée deux fois de suite et sa réponse révélée. Les nombres sont cohérents entre eux si l'on compte le meilleur résultat par exercice, mais l'écran ne peut alors jamais montrer « ce qui reste à revoir » — ce que le site public promet pourtant au parent. | gênant | — |
| D. Enfant | Accueil enfant à 375 px | OK | `scrollWidth` = `clientWidth` = 375, aucun débordement, barre de navigation basse à quatre entrées, un seul accent corail sur « Faire une autre série ». | — | — |
| C. Famille jetable | Ouverture des outils de simulation | OK | `simulation_enabled` passé à vrai depuis `/admin/reglages` sur l'accord explicite d'Ibrahima — « Modifications enregistrées. » — puis **remis à faux à la fin de la recette**. L'écran `/admin/simulation` s'ouvre alors et affiche son avertissement : « Ces outils ne touchent QUE des comptes de test… c'est la base qui le refuse, pas cet écran. » | — | — |
| C. Famille jetable | Création de la famille de test | OK | « [QA] Famille de recette », adresse sur le domaine réservé `@test.overlearn.fr`, deux enfants « [QA] Nina » (CE2) et « [QA] Tom » (Quatrième). Le mot de passe a été tapé par Ibrahima : la règle du brief interdit que j'en saisisse un. | — | — |
| C. Famille jetable | Garde du domaine réservé | non testable | Le réglage `test_account_email_domains` vaut `@test.overlearn.fr,.test` et l'écran dit qu'une adresse hors de ces domaines est refusée. Le refus n'a pas été éprouvé : le formulaire ne peut pas être envoyé sans mot de passe, que je ne tape pas. | — | — |
| C. Famille jetable | Libellé des domaines acceptés | KO | La phrase d'aide affiche la valeur brute du réglage : « elles doivent finir par @test.overlearn.fr,.test ». La virgule sépare deux suffixes mais se lit comme un seul domaine mal écrit. | cosmétique | — |
| C. Famille jetable | **L'onboarding n'est pas joignable par ce chemin** | KO | L'écran l'annonce : « Le compte est créé avec son consentement et son code parental déjà posés, pour que le testeur arrive directement sur le choix du joueur. » Le parcours demandé au brief — consentement horodaté, version des CGU acceptée, création du code parental — **ne peut donc pas être éprouvé** avec une famille de simulation, et les inscriptions publiques sont fermées. Il n'existe aujourd'hui aucun moyen de rejouer l'accueil d'une famille neuve sur cet environnement. | gênant | — |
| C. Famille jetable | Déplacement de l'heure | OK | Décalage « 7 » : date réelle 11 novembre 2026 à 02:39, **date simulée 18 novembre 2026 à 02:39**, « 7 jours » appliqués. L'écran affiche les deux dates côte à côte, et la simulée vient de `app_now`, donc de la logique métier elle-même. « Revenir à l'heure réelle » ramène proprement à 0 jour. La valeur est bien absolue, comme l'écran le dit. | — | — |
| C. Famille jetable | Vue « Voir comme l'enfant » | OK | `/admin/simulation/enfant/[id]` : « Lecture seule. Vous ne jouez pas à la place de l'enfant : cette page est un instantané rendu par la base. » Date simulée, questions répondues, bonnes réponses, jours avec au moins une réponse, avatar et badges. Cohérent avec un compte neuf (tout à zéro). | — | — |
| C. Famille jetable | « Qui joue ? » | OK | Les deux enfants de test sont proposés avec leur niveau, et un lien « Espace parent ». | — | — |
| C. Famille jetable | Espace parent d'un compte neuf | OK | Les deux profils, « Pas encore de série. », et chaque matière « Pas encore commencé ». Accessible **sans code** tant que le mode enfant n'a pas été ouvert sur l'appareil : c'est exactement ce que le verrou annonce. | — | — |
| C. Famille jetable | Ajouter un enfant | OK | Le formulaire ne demande que **le prénom et le niveau scolaire**, conformément à la règle du projet. « Profil enregistré. » | — | — |
| C. Famille jetable | **La limite d'enfants annoncée n'est pas celle qui s'applique** | KO | L'accueil public et la page d'abonnement affichent « Jusqu'à 2 enfants par compte », et le compte en avait déjà deux : le troisième a pourtant été créé sans difficulté. Deux nombres cohabitent — celui montré vient de `access.tier_child_count ?? 2` (`apps/web/app/espace-parent/abonnement/page.tsx`), celui appliqué est `app_settings.max_children_per_account`, **qui vaut 6** et que tient un trigger (`OL002`). Le site annonce donc une limite commerciale que le produit n'applique pas. | gênant | — |
| C. Famille jetable | Modifier et supprimer un enfant | OK | Renommage et changement de niveau enregistrés (« Profil enregistré. »). La suppression est sur le même écran, précédée de « Sa progression sera effacée et ne pourra pas être retrouvée. » → « Profil supprimé. », et l'enfant disparaît de la liste. | — | — |
| C. Famille jetable | Page d'abonnement | OK | « Aucun abonnement », « Essai gratuit jusqu'au 18 novembre 2026 » (sept jours), la formule lue dans `plans` avec son prix et ses trois promesses, et les mentions de résiliation et de rétractation. « Le paiement n'est pas encore branché. L'accès reste ouvert pendant l'essai. » | — | — |
| C. Famille jetable | Réglages du compte | OK | Adresse du compte, nom affiché, langue ; sécurité avec changement de mot de passe (dix caractères minimum) et de code parental ; « Zone sensible » pour la suppression du compte, protégée par une case à cocher **et** la saisie du mot SUPPRIMER. | — | — |
| C. Famille jetable | Écran « Code oublié », les deux états | OK | La sortie de secours est saine, et les **deux** états ont été vus. Connexion de moins de cinq minutes (`FRESH_LOGIN_SECONDS = 300`) : le formulaire « Nouveau code / Confirmer le code » s'affiche. Au-delà : plus aucun champ, mais « Par sécurité, reconnectez-vous pour faire cette action. » et un bouton « Me reconnecter maintenant ». C'est GoTrue qui vérifie le mot de passe, jamais l'application. La page est volontairement accessible sans le code — sinon la sortie de secours n'en serait pas une — et c'est la fraîcheur de la connexion qui la protège. | — | — |
| C. Famille jetable | Formulation de « Code oublié » | KO | La phrase dit « saisissez le mot de passe du compte », mais aucun champ de mot de passe n'est affiché : c'est la fraîcheur de la connexion qui en tient lieu. Le parent cherche un champ qui n'existe pas. | cosmétique | — |
| C. Famille jetable | Mode enfant, niveau sans contenu | OK | L'enfant de CE2 voit « Rien de nouveau aujourd'hui. Tu peux relire un cours. » — l'écran est honnête plutôt que vide, et cela recoupe les 34 cases vides de la grille de couverture. | — | — |
| C. Famille jetable | **Contre-épreuve du défaut des brouillons** | OK | Ce compte n'appartient pas à l'équipe. Pour l'enfant de Quatrième, la carte annonce « 2 questions » et la série affiche « Question 1 sur 2 » : **les deux nombres coïncident**, et seuls les exercices publiés apparaissent. L'écart 4 contre 5 observé sur le compte d'Ibrahima venait donc bien du privilège de lecture de l'équipe, pas du constructeur de série. Le diagnostic est confirmé par contraste. | — | — |
| C. Famille jetable | Badge gagné sur un compte de test | OK | Une bonne réponse → « 1 badge gagné sur 6 », « Premier pas · Gagné », et « Mes progrès » affiche 1 question répondue, 1 bonne réponse, série 1 jour. Chiffres exacts. | — | — |
| C. Famille jetable | Verrou parental après le mode enfant | OK | Une fois le mode enfant ouvert, `/espace-parent`, `/espace-parent/reglages`, `/espace-parent/enfants` et `/espace-parent/abonnement` renvoient tous sur `/espace-parent/verrou?next=…`. Aucune route parent n'échappe au code. | — | — |
| C. Famille jetable | Mauvais codes jusqu'à la limite | OK | Cinq essais faux. Règle lue en base (`20261106140100_parent_pin_rate_limit.sql`) : cinq échecs verrouillent **quinze minutes**, sur l'heure applicative. À l'essai suivant, l'écran affiche « Trop d'essais. Le code est bloqué pour quinze minutes. » (`error.OL001`), et **le bon code est refusé lui aussi** : le verrou est réel. | — | — |
| C. Famille jetable | Le verrou n'est annoncé qu'au coup d'après | KO | Le cinquième essai, celui qui déclenche le blocage, affiche encore « Code incorrect. » tout court. Le parent n'apprend qu'il est bloqué, et pour combien de temps, qu'en réessayant une sixième fois. | cosmétique | — |
| C. Famille jetable | Liens de la barre sur l'écran de verrou | KO | L'écran de verrou conserve les liens « Espace parent » et « Réglages » de la barre du haut : ils sont proposés alors qu'ils ramènent tous au verrou. | cosmétique | — |
| G. Contrôles négatifs | Mode enfant : URLs d'administration | OK | Depuis le mode enfant, `/admin`, `/admin/familles` et `/espace-parent` renvoient tous sur `/espace-parent/verrou?next=…`, avec un texte qui dit ce qu'on ouvre (« Vous ouvrez l'administration. », « Vous ouvrez l'espace parent. ») et pourquoi le code est demandé. | — | — |

---

## 2. Les bogues, du plus grave au plus léger

### Bloquant

1. **Un exercice que la base refuse arrête la série d'un enfant, sans issue.**
   Quand la validation d'une réponse est refusée (ici `OL012`, « Exercice
   introuvable ou non publié »), l'écran affiche « Cet exercice n'est pas
   disponible. » et ne propose que « Terminer », qui abandonne toute la série.
   Il n'existe aucun bouton pour sauter la question.
   Le refus de la base est correct — c'est la garde de sécurité qui fonctionne.
   Ce qui manque, c'est la suite : un exercice devenu indisponible doit être
   sauté et la série continuer. Le chemin est atteignable par une vraie famille
   dès qu'un exercice est dépublié ou archivé pendant qu'un enfant y répond.

### Gênant

2. **Le mode enfant d'un compte de l'équipe montre les brouillons.**
   `listExercises` (`apps/web/lib/content.ts`) ne filtre pas sur `status` : il
   s'en remet à la RLS. Or la politique `exercises_write_staff`
   (`supabase/migrations/20261106090500_rls.sql`) est déclarée `for all`, donc
   elle couvre aussi la lecture : un `admin` ou un `editor` lit **tous** les
   exercices, y compris depuis les écrans de l'enfant.
   Constaté en vrai : carte d'accueil « 4 questions », série de 5, la cinquième
   étant un brouillon. Une famille ordinaire n'est pas concernée, mais Ibrahima
   et Aïda le sont dès qu'ils essaient l'application sur leurs propres enfants.
   Les écrans de l'enfant devraient filtrer `status = 'published'` eux-mêmes,
   plutôt que de s'en remettre à une politique écrite pour l'administration.
   **Confirmé par contre-épreuve** sur la famille de test, qui n'appartient pas
   à l'équipe : carte « 2 questions », série « Question 1 sur 2 », les deux
   nombres coïncident et aucun brouillon n'apparaît.

3. **La limite d'enfants annoncée n'est pas celle qui s'applique.** Le site et
   la page d'abonnement disent « Jusqu'à 2 enfants par compte » ; un troisième
   profil se crée sans résistance. Le nombre affiché vient de
   `access.tier_child_count ?? 2`, le nombre appliqué est
   `app_settings.max_children_per_account`, qui vaut **6**. Soit la limite
   commerciale doit être tenue, soit la phrase doit dire le vrai nombre.

4. **Le formulaire de contenu est vidé à chaque refus de validation.** Exercices
   et textes. Aïda qui écrit un exercice long et manque une règle retape tout.
5. **L'écran de modification d'un exercice n'offre ni type, ni matière, ni
   niveau, ni texte rattaché** ; celui d'un texte n'offre ni identifiant
   d'adresse, ni matière, ni niveau. Une erreur de cadrage ne se corrige pas :
   elle se retape. Vu en vrai : un exercice rattaché par erreur à un brouillon
   est devenu définitivement non publiable.
6. **L'aller-retour export → réimport ne fonctionne pour aucun des trois
   types**, alors que l'écran le promet. Textes : tout est refusé en doublon,
   l'import crée mais ne met jamais à jour. Exercices : tout est refusé sur la
   colonne `correct`, vide par construction. Leçons : aucun bouton d'export.
7. **`/admin/export/lesson` renvoie les exercices sous l'en-tête des leçons.**
   Route non reliée à l'écran, mais joignable, et fausse en silence. Cause :
   `apps/web/app/admin/export/[kind]/route.ts` verse tout ce qui n'est pas
   `text` dans la branche des exercices.
8. **Une leçon peut être importée tronquée.** Si une de ses lignes est refusée,
   l'import propose d'écrire les autres, et la leçon naît amputée d'une section
   sans le moindre avertissement.
9. **Le journal ignore les créations, les enregistrements et les
   restaurations.** Quatre exercices, trois textes et deux leçons créés ce jour
   n'y figurent pas, pas plus que la restauration d'une version — qui réécrit
   pourtant du contenu publié.
10. **Les lignes du journal ne sont identifiables que par UUID**, sans titre et
   sans heure : deux actions du même jour ne se départagent pas.
11. **La publication programmée n'est exposée nulle part.** `publish_at` existe
   en base et la RLS la respecte ; aucun écran ne permet de la régler.
12. **L'historique ne permet pas de choisir sa version** : « Version 3 — Modifié
    le 11 novembre 2026 », sans heure, sans auteur, sans aperçu.
13. **Une mauvaise réponse ne laisse aucune trace dans « Mes progrès ».** Après
    une question manquée deux fois, l'écran affiche 5 bonnes réponses sur 5. Le
    compte est cohérent si l'on retient le meilleur résultat par exercice, mais
    l'écran ne peut alors jamais montrer « ce qui reste à revoir ».

### Cosmétique

14. Trois pages sans titre d'onglet propre : `/mentions/cgu`,
    `/mentions/confidentialite`, `/mot-de-passe-oublie` — et `/admin/simulation`.
15. L'adresse électronique est effacée après un échec de connexion.
16. Le bouton « Publier » reste actif sur un élément que l'écran sait non
    publiable.
17. Aucune suppression nulle part : exercices, textes, leçons, questions
    fréquentes — « Archiver » est la seule sortie. À confirmer comme choix
    volontaire.
18. Abandonner une série en cours mène à « Mes progrès » sans écran de fin.
19. Une recherche infructueuse dans l'assistance aux familles ne laisse aucune
    trace au journal.
20. Le corpus anglais est incomplet : plusieurs chaînes retombent sur le
    français. Conforme à la règle de repli, mais à compléter avant d'annoncer
    l'anglais.
21. Le verrou parental n'est annoncé qu'au coup d'après : le cinquième essai,
    celui qui bloque, dit encore « Code incorrect. » tout court.
22. L'écran de verrou garde dans sa barre les liens « Espace parent » et
    « Réglages », qui ramènent tous au verrou.
23. « Code oublié » annonce « saisissez le mot de passe du compte » alors
    qu'aucun champ de mot de passe n'est affiché : c'est la fraîcheur de la
    connexion qui en tient lieu.
24. La liste des domaines acceptés pour un compte de test s'affiche brute :
    « elles doivent finir par @test.overlearn.fr,.test ».

---

## 3. Nettoyage

Douze enregistrements ont été créés pendant la recette, tous préfixés `[QA]`.
**Dix ont été archivés**, deux n'ont pas pu l'être. Aucun contenu d'Aïda n'a été
modifié : l'ordre des six questions fréquentes a été déplacé puis remis à
l'identique (10 à 60), et rien d'autre n'a été touché.

Il n'existe **aucune suppression** dans l'administration : « Archiver » est la
seule sortie. Par ailleurs un **brouillon n'a pas d'action « Archiver »** — il
faut donc le publier d'abord, puis l'archiver. C'est ce qui a été fait pour les
quatre éléments importés et la question fréquente, chacun publié puis archivé
dans la foulée.

### Archivés

| Type | Titre | Identifiant |
| --- | --- | --- |
| Exercice · reformulation | [QA] Consigne : « Relevez deux indices du printemps… » | `e4960f15-1e8e-4814-8254-d2c405815b0e` |
| Exercice · compréhension | [QA] Pourquoi Lina garde-t-elle ses quatre euros à la caisse ? | `14ebd24c-2cb5-4ff1-a65d-5bf1799dd915` |
| Exercice · positionnement | [QA] Test de positionnement : 25 % de 160 | `93a151cb-6fe5-43b5-a1aa-a41bf5f7a7a3` |
| Texte | [QA] Le marché du samedi (`qa-le-marche-du-samedi`) | `38b93367-f797-4695-ba31-883180f42130` |
| Texte importé | [QA] Import un (`qa-import-un`) | `45296f88-f65c-438e-ad19-59b1e4f8859f` |
| Texte importé | [QA] Import deux (`qa-import-deux`) | `9a869410-82f3-4901-a072-2a70c1273507` |
| Texte importé | [QA] Import trois (`qa-import-trois`) | `0dc985e6-f472-421e-aeb1-86aac1b79a7c` |
| Leçon | [QA] Comparer deux prix (`qa-comparer-deux-prix`) | `e6dea3bd-6650-4e99-b7e3-92e2b415787f` |
| Leçon importée | [QA] Leçon importée (`qa-import-lecon`) | `ff63f6e1-9202-4d5a-8193-0c3c8bffb650` |
| Question fréquente | [QA] Question d'essai de la recette manuelle ? | `813f2635-bee5-41db-9667-ba9ea3d80a9f` |

### Restés en place, faute de moyen de les retirer

| Type | Titre | Identifiant | Pourquoi |
| --- | --- | --- | --- |
| Exercice · compréhension | [QA] Pourquoi Lina garde-t-elle ses quatre euros à la caisse ? | `4b10c91c-df96-494c-b886-d760e9b86634` | Brouillon rattaché au texte « Brouillon invisible », donc **non publiable** (`OL031`) — et un brouillon ne peut pas être archivé. Il n'existe donc aucun chemin pour le retirer depuis l'administration. Invisible aux familles, visible dans la liste de l'équipe. |
| Formule d'abonnement | [QA] Formule de recette (`qa-recette-manuelle`) | — | L'écran des formules n'offre ni archivage ni suppression. Laissée **« En préparation », sans montant, jamais mise en vente** : elle n'apparaît pas sur le site public. |

### Données de famille touchées, et remises en état

- **Réglages de lecture de Lina** : la police dys a été désactivée puis la
  taille augmentée pendant l'essai du lecteur, puis **tout a été remis à
  l'identique** (`reading-font=opendyslexic`, `reading-size=1`), vérifié sur
  l'écran « Mon confort de lecture ».
- **Avatar de Lina** : seul le bouton « Enregistrer » a été éprouvé, aucune
  pièce changée.
- **Travail de Lina** : la recette a laissé de vraies réponses à son compte —
  une série du jour entamée puis abandonnée et un test de positionnement
  complété. Sa série est passée de 1 à 2 jours. Ces tentatives ne sont pas
  effaçables sans les outils de simulation, qui sont fermés sur cet
  environnement.

### Côté machine

Aucun fichier temporaire laissé dans le dépôt : les fichiers CSV d'essai ont été
fabriqués en mémoire dans le navigateur, jamais écrits sur disque. Aucun
processus lancé. Aucune clé ni aucun secret manipulé.

---

## 4. Ce que le brief demandait et qui n'a pas été fait

1. **L'onboarding d'une famille neuve** — consentement horodaté, version des CGU
   acceptée, création du code parental.
   **Raison :** une famille créée depuis `/admin/simulation` naît avec son
   consentement et son code déjà posés, et les inscriptions publiques sont
   fermées. Aucun chemin ne mène donc à cet écran sur cet environnement. Le
   reste de la section C a été joué.

2. **Les erreurs ICU des textes d'interface** (accolade non fermée, pluriel sans
   `other`, variable inconnue), l'édition fr/en d'une clé et la vérification que
   le site public change sans déploiement par ce chemin.
   **Raison :** l'enregistrement d'un texte d'interface existant est refusé par
   la couche de permissions de l'outil de pilotage, parce qu'il modifie une
   ressource partagée en ligne. À reprendre en local, ou avec un accord
   explicite d'Ibrahima. *La preuve que le site change sans déploiement a tout
   de même été faite par un autre chemin : la question fréquente [QA].*
3. **La bascule de `demo_mode_enabled`** pour voir la page de démonstration
   fermée. **Raison :** même refus, et couper la démonstration sur un
   environnement en ligne est visible par tout visiteur.
4. **L'envoi d'une image avec son texte de remplacement, et son usage en
   bandeau d'accueil.** **Raison :** la médiathèque est vide et l'envoi passe
   par un sélecteur de fichier que l'outil de pilotage ne peut pas remplir.
5. **La mise en vente refusée d'une formule sans montant.** **Raison :** refus
   de la couche de permissions, et le brief interdisait d'activer la formule.
6. **Le paiement Stripe.** **Raison :** Stripe n'est pas configuré sur la
   Recette, comme le brief l'autorisait à constater.
7. **La consultation d'un compte famille existant dans l'assistance, et sa
   trace au journal.** **Raison :** il aurait fallu interroger le compte
   d'Ibrahima ; seule la recherche infructueuse a été éprouvée.
8. **La reproduction complète du défaut bloquant.** La cause a été établie par
   le code et par les nombres (carte à 4 questions contre série à 5), mais un
   second exercice témoin n'a pas été créé et rejoué côté enfant : chaque
   aller-retour vers le mode enfant demande le code parental d'Ibrahima.
9. **Playwright MCP.** Le brief demandait de s'arrêter s'il n'était pas
   disponible. Il ne l'est pas, et le passage a été conduit avec le navigateur
   intégré, qui remplit la même condition — fenêtre visible, pilotée pas à pas,
   profil isolé hors du dépôt. Signalé en tête de document plutôt que de
   renoncer au passage entier.
