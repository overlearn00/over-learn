# Over'Learn — Tâches

## Numérotation des phases (fixée le 2026-11-06)

0 = fondations · **1 = comptes familles sur le web** · 2 = apprentissage (avatar,
positionnement, exercices, textes, lecture dys, progression, badges,
notifications, Stripe en mode test) · 3 = administration · 4 = tests et
simulation · 5 = iOS · 7 = Android. Détail : `docs/brief-phase-1.md`.

## En cours

### 2026-12-31 — audit complet, avant Google Play

Demande : `docs/brief-audit-complet.md`. Plan en neuf lots :
`docs/plan-audit-complet.md`. Audit d'abord, corrections après accord
d'Ibrahima. Les constats de sécurité ouverts ne s'écrivent pas ici : le dépôt
est public.

- [x] **Lot 1 — sécurité et RGPD** : terminé et en ligne (PR 150, 151 et 152).
      Audit rendu le 2026-12-31, corrections en trois PR. La première (ADR 0095) porte la preuve d'adulte sur le site, la
      déconnexion sans réseau dans les applications, les en-têtes et les actions
      de CI épinglées. La deuxième (ADR 0096) porte les règles tenues par la base.
      La troisième (ADR 0097) porte la lecture des familles par l'équipe.
- [x] **Lot 3 — paiement** : corrections en ligne (PR 153 et 154). Restent deux
      gestes hors du code.
  - [x] Abonnement, résiliation, suppression du compte (ADR 0098), branche
        `audit/pr-d-abonnement`.
  - [x] Droit d'accès en base : période payée, délai de sept jours, lecture
        fermée à l'expiration, remboursement total (ADR 0099), branche
        `audit/pr-e-droit-acces`.
  - [ ] À activer avec l'accord d'Ibrahima : la tâche planifiée qui appelle
        `/api/stripe/rattrapage` (avec `CRON_SECRET`), les événements
        `customer.subscription.paused` et `resumed`, `invoice.paid`,
        `invoice.payment_failed` et `charge.refunded` sur l'adresse du webhook, et
        le portail client de Stripe pour la carte et les factures.
  - [ ] À essayer avec le vrai Stripe en mode test : payer, résilier, reprendre,
        ouvrir le portail, supprimer le compte, refuser une carte, rembourser.
- [ ] **Lot 2 — moteur SQL** : audit rendu, corrections en deux PR.
  - [x] Écrans, branche `audit/lot2-pr-1-ecrans` : un second clic n'envoie plus
        une seconde réponse, le temps passé arrive au parent, un test de
        positionnement passé se dit avec sa date (trois clients), et l'écran de
        fin ne laisse plus la série ouverte (PR #155, en ligne).
  - [x] Base, branche `audit/lot2-pr-2-base` : le fuseau de la famille suit
        l'appareil sur les trois clients (ADR 0100) ; les badges comptent des
        questions différentes, et l'entraînement commence par les questions
        jamais vues (ADR 0101) ; lire le texte garde la série ouverte ; tout
        régler suffit à faire l'exercice du jour ; une question réussie ne se
        rejoue pas ; un temps impossible ne fait plus perdre la réponse.
  - [ ] À décider avec Ibrahima : la politique de confidentialité ne nomme pas
        encore le fuseau horaire du parent. La phrase est proposée, rien n'est
        écrit ni publié.
  - [ ] Vus à la relecture de la PR 2, non corrigés :
    - [ ] une réponse fausse renvoyée après une réponse du serveur perdue compte
          comme un second essai ; il faudrait une clé d'envoi ;
    - [ ] site : le premier clic attend la fin de l'appel du fuseau, et un
          appareil en UTC refait cet appel à chaque ouverture ;
    - [ ] erreur brute `23505` quand deux bonnes réponses à la même question
          arrivent au même instant ;
    - [ ] l'exercice du jour se dit fait après une seule réponse, une fois la
          série fermée : choix de produit déjà écrit, à confirmer.
- [ ] Lots 4 à 9. À reprendre au lot 4, vus pendant le lot 2 :
  - [ ] Site : après une réponse, le focus du clavier retombe en haut de la page.
  - [ ] Site : quitter une série en cours par un onglet la laisse ouverte ;
        l'iPhone la ferme.
  - [ ] Site : page d'erreur en anglais quand le réseau coupe pendant l'envoi.

### 2026-12-26 — l'administration native, avant Google Play

Demande d'Ibrahima : « Je veux que le panel admin soit 100% parité entre web et
les app ios et and... Prend pas de raccourci. » Plan : `docs/plan-admin-natif.md`
(six lots), décision : ADR 0092. **La production Google Play attend la fin de
l'administration.**

- [x] **A1 à A5 — toute l'administration, écrite en natif sur iPhone et sur
      Android** (2026-12-27, PR #129 à #145) : exercices, textes, leçons,
      référentiels, site public, images, import et export, familles, journal,
      simulation, réglages, formules, mentions légales, équipe.
- [x] **Les gestes qui exigent une clé secrète passent par le site** (décision
      d'Ibrahima, ADR 0093) : inviter un membre, créer une famille de test,
      aligner une formule avec Stripe, lire son état chez Stripe.
- [x] **Parité vérifiée** : les 590 textes d'administration comparés entre le
      site, l'iPhone et Android, chaque écart relu dans le code. Aucun écran ni
      aucune action du site ne manque dans les applications.
- [x] **Le site aligné sur les applications** (PR #145 et #146) : confirmation
      avant chaque geste définitif, image supprimée par un administrateur
      seulement, adresse d'un texte figée après le brouillon.
- [x] **Les tests d'interface Android se jouent sur un émulateur de GitHub**
      (PR #147, ADR 0094) : 256 tests, 128 captures, toutes regardées. Ils ont
      trouvé un vrai défaut, corrigé : l'interligne choisi par un enfant ne
      changeait rien à son texte.
- [ ] **Essayer avec Ibrahima les quatre gestes qui passent par le site** : aucun
      n'a encore été joué contre le vrai serveur.
- [ ] **Voir l'administration sur un vrai téléphone**, avec un vrai compte :
      choix d'une photo, import et export compris. Rien ne l'a encore prouvé.
- [x] **Version TestFlight 742 avec l'administration complète** (2026-12-27),
      ouverte aux trois testeurs du groupe, Aïda comprise. L'APK Android de test
      du même code est sur GitHub (exécution 52059238002, gardé 14 jours).
- [ ] **Paquet Android signé pour Google Play** : `scripts/android-bundle.sh`,
      mot de passe tapé par Ibrahima.
- [x] **Couper en deux le parcours iPhone « créer un exercice »**
      (`AdminUITests`) : il dure de 115 à 164 s pour une limite de 180, et une
      machine lente de GitHub l'a fait échouer à 185 s alors que tout était juste
      (exécution 52044490385), puis à 223 s (exécution 53032412559). Coupé le
      2026-12-31, sans perdre une vérification.
- Limites connues, laissées telles quelles : un import renvoyé après une réponse
  perdue peut créer des brouillons en double ; l'adresse d'une leçon reste
  modifiable après publication ; un éditeur qui appelle l'API à la main peut
  détacher puis supprimer un fichier image ; sur le site, retirer son propre
  second facteur ne demande pas de confirmation.
- [x] **Page publique de suppression de compte** (PR #128), en ligne :
      `/suppression-compte`, avec l'adresse de contact réglable dans
      l'administration (`support_email`).
- [x] **Politique de confidentialité 2026-12 déposée en brouillon** (PR #130),
      texte français validé par Ibrahima.
- [ ] **Ibrahima la publie** depuis `/admin/mentions`, avant l'ouverture des
      inscriptions. Les parents inscrits devront l'accepter.
- [x] **Application créée dans la Play Console** (`fr.overlearn.app`) ; textes,
      icône, bandeau et adresse de contact enregistrés en brouillon. Le paquet
      signé se fabrique avec `scripts/android-bundle.sh` (PR #127).
- [ ] **Finir la fiche Google** (catégorie enregistrée le 2026-12-27) : captures,
      onze déclarations montrées à
      Ibrahima avant validation, compte d'examen, puis ouverture des
      inscriptions (accord donné) et envoi en production.
- [ ] **Avant d'ouvrir les paiements** : supprimer un compte n'arrête pas
      l'abonnement Stripe, et aucun lien de résiliation n'a été trouvé sur le
      site.
- [ ] **Faire relire les textes légaux** par un juriste.

### 2026-12-24 — parité des applications, et la mise entre les mains d'Aïda

- [x] **Android et iOS sont à parité avec le site** (PR #121 et #120). Écarts
      voulus : l'achat d'abonnement et l'administration restent sur le site.
- [x] **Changer d'enfant demande le code parental**, sur le site, Android et
      iOS (décision d'Ibrahima, PR #123 et #124, ADR 0076).
- [x] **Une seule base pour la recette et la production** (PR #118, ADR 0091).
- [x] **L'APK Android de test se fabrique sur GitHub** (PR #122, workflow
      « APK Android de test »). Le premier, `overlearn-test-30963c1.apk`, est
      remis à Ibrahima pour Aïda.
- [x] **L'application iOS est sur TestFlight** (2026-12-26, build 592 ;
      orientations déclarées, PR #126).
- [x] **Aïda est dans le groupe TestFlight** (version 592 installée le
      2026-12-26).
- [ ] **Donner un compte parent à Aïda** (inscriptions fermées), créé par
      Ibrahima dans Supabase.
- [ ] **Coller le modèle « Reset password »** (`supabase/templates/recovery.html`)
      dans le tableau de bord Supabase : sans lui, le lien de mot de passe
      oublié ne marche pas depuis les applications.
- [ ] Mis de côté jusqu'aux premiers clients : sauvegardes (PR #119), clé
      `common.saved` absente du site.

### 2026-12-22 — les deux fiches de magasin, et la cible de déploiement

Quatre lots fusionnés depuis la vidéo pour Aïda — N5, O4, P1 et A7 — avec les
deux briefs qui les ont commandés (PR #111 et #113). Aucun n'a été cru sur
parole : chaque barrière nouvelle a été mise en échec avant d'être acceptée.

- [x] **Un niveau scolaire se ferme sans migration ni déploiement** (PR #112,
      lot N5). L'écran d'administration liste les douze niveaux avec le contenu
      publié à chacun et le nombre d'enfants inscrits — un nombre, jamais un
      prénom. Fermer un niveau le retire des nouveaux profils sans déplacer
      l'enfant qui y est déjà : il garde le sien, avec la mention « Ce niveau
      n'est plus proposé aux nouveaux profils ». Le lot a dévié de son brief sur
      un point, et il avait raison : il a rebâti `content_coverage()` avec
      `p_include_closed`, sans quoi un niveau fermé disparaît de la grille de
      couverture et personne ne peut plus voir s'il mérite d'être rouvert.
      La dent du lot a été montrée : élargir la politique RLS au rôle `tutor`
      fait rougir `database` seule, les cinq autres contrôles restant verts
      (`e36dbe6`, révoqué par `9536bbd`).

- [x] **L'icône iOS est posée dans le binaire** (PR #114, lot O4). Copie
      identique octet pour octet à la source de marque, 1024 × 1024 sans canal
      alpha. `xcrun actool` a été joué à la main : le plist partiel porte bien
      `CFBundleIconName` et engendre les variantes iPhone et iPad depuis
      l'unique 1024. La barrière a été falsifiée deux fois — un octet changé
      dans la copie, puis le `pbxproj` remis à vide — et elle a refusé les deux
      fois.

- [x] **Le déploiement sait vers quelle cible il écrit** (PR #115, lot P1).
      Le danger n'était pas « on ne sait pas déployer en production », mais que
      la cible soit implicite : six secrets au niveau du dépôt et un seul
      environnement `recette` suffisaient à ce qu'un travail nommé
      « production » écrive dans Recette en s'annonçant comme la production.
      `.github/cibles.json` déclare désormais les cibles, et le déploiement en
      tire son groupe de concurrence et l'hôte de sa fumée. Le test du garde a
      été rejoué ici : onze cas, onze refus — dont un que l'ancien contrôle
      **acceptait**, `rpqlcqtzoeqyaajoxlrz.supabase.co.exemple-pirate.net`. Un
      hôte pirate suffixé passait avant ce lot.

- [x] **Le dépôt sur Google Play est préparé** (PR #116, lot A7).
      `docs/android/depot-play.md` est le jumeau du document Apple :
      Sécurité des données question par question, politique Familles
      confrontée ligne à ligne, IARC, signature, mode d'emploi en huit étapes.
      `docs/fiches-magasins.md` porte les textes des deux fiches en deux jeux —
      celui d'aujourd'hui n'annonce que les niveaux réellement servis, parce
      qu'une fiche qui promet « du CP à la Terminale » avec un seul niveau
      rempli est un motif de rejet 2.1 chez Apple et un mensonge à une famille.
      Huit captures 1080 × 2400 en RVB sans alpha, mesurées depuis les objets
      git avec `file` plutôt qu'avec la barrière qui les a produites.

- [x] **Deux erreurs rattrapées par le passage réel, pas par la lecture**
      (lot A7). Google plafonne à **huit** captures de téléphone, quand le
      parcours en produit neuf — le document l'ignorait avant d'avoir essayé.
      Et le parcours dépose ses clichés d'échec dans le dossier de vitrine :
      l'un s'appelait `a7-store-echec-licence-atkinsonhyperlegible.png` et
      serait parti chez Google. La barrière refuse maintenant toute image du
      dossier qui ne s'appelle pas `fiche-N`. Le script de recette n'a pas été
      touché : un cliché d'échec doit continuer d'être pris.

- [x] **Les textes légaux ne bloquent plus rien.** Vérifié en ligne :
      `/mentions/cgu` et `/mentions/confidentialite` sont publiés et lisibles
      sans compte, version `cgu-2026-01` et `confidentialite-2026-01`.

- [ ] **Le parcours de recette Android échoue sur l'écran des licences.**
      « L'écran des licences n'affiche pas le texte de "atkinsonhyperlegible" »
      (`scripts/recette-android.sh:2746-2749`), après treize minutes de
      défilement ; `fraunces` et `lexend` sont trouvées. Conséquence : l'étape
      qui retire le canal alpha est conditionnée au succès, donc **sautée**, et
      tout passage du workflow de captures finit rouge quel que soit le lot.
      Sans rapport avec A7. Demande son lot.

- [x] **Réglé par la PR #127.** Le `versionCode` Android était tapé à la main (`versionCode = 1`,
      `apps/android/app/build.gradle.kts:65`), quand iOS calcule le sien par
      `git rev-list --count HEAD`. Le deuxième téléversement sera refusé, après
      les minutes d'envoi. Un script d'archive Android réglerait ce point et la
      fabrication du bundle d'un coup.

- [ ] **Le projet Supabase de production n'existe pas.** La cible `production`
      de `.github/cibles.json` a ses trois champs vides et le dépôt n'a que les
      environnements `recette` et `recette-depart`. **Aucun binaire ne doit
      partir vers un magasin tant que l'application parle à Recette** : les
      données des premières familles atterriraient dans la base que les tests
      écrivent et effacent. Procédure : `docs/mise-en-production.md`.
      Ibrahima a choisi le plan gratuit pour commencer — un projet gratuit se
      met en pause après une semaine sans activité, ce que le document dit.

- [ ] **Quatre décisions restent au clavier d'Ibrahima** (ADR 0054) : le
      Team ID de signature, le compte de démonstration pour la revue d'Apple,
      le questionnaire de classification par âge, et la relecture juriste.
      Recommandation enregistrée pour la catégorie : Éducation, 4+, hors
      « Kids », parce que la tranche d'âge imposée par « Kids » exclurait les
      lycéens.

- [ ] **Une décision pour Aïda** : la capture de lecture montre
      « Démo — Lire une moyenne », le catalogue de Recette étant ce qui est
      photographié. Rien ne l'interdit chez Google, mais le mot « Démo » sur
      une vitrine se tranche — publier une ressource au titre définitif avant
      de reprendre les captures, ou l'assumer.

### Nuit du 2026-12-10, fin — la vidéo pour Aïda, et trois lignes de ce fichier qui mentaient

- [x] **Un film muet de 4 min 01 traverse l'app iOS** (PR #109, lot V1). Dix
      moments du produit dans l'ordre : connexion, consentement, code parental,
      ajout d'un enfant, accueil, onglet Cours et lecture paginée, taille du
      texte et thème sombre, série d'exercices avec le « Pourquoi » tenu à
      l'écran, sortie par le code, espace parent. Le film vit hors du dépôt
      (`~/ClaudeScratch/over-learn/2026-12-10/overlearn-ios-demo.mp4`, 3,8 Mo) :
      un binaire de démonstration n'a rien à faire dans l'historique. Ce qui
      est versionné est l'instrument — `scripts/demo-video-ios.sh` et
      `apps/ios/OverlearnUITests/DemoVideo.swift`.

- [x] **La durée a été tranchée par Ibrahima, pas subie : 4 min 01, aucun
      écran retiré.** Le brief visait 2 min. Sur 241,6 s mesurées, 78 s sont des
      respirations volontaires (46 pauses) et **163 s du temps mécanique** de
      l'app — lancement, frappe, réseau, animations, défilements. En supprimant
      toutes les respirations, donc en rendant le film illisible, il resterait
      2 min 43 : tenir la cible imposait de retirer des écrans. Les deux coupes
      chiffrées restent notées dans `docs/brief-v1-video-demo.md` pour le jour
      où un film plus court sera demandé.

- [x] **UN FILM QUI TIENT LA DURÉE VOULUE N'EST PAS UNE PREUVE QU'IL EST
      JUSTE.** Une marche de 258 s a rendu un fichier de 136 s, **sans une
      seule erreur** : `simctl` perd des images sous charge et le ré-encodage
      les repose à cadence régulière. Le film paraissait parfait et respectait
      même la cible de 2 min ; il était deux fois trop rapide. La durée
      attendue était donc le **symptôme** de l'avarie, pas son démenti. Le
      script compare désormais la durée du fichier à la durée réellement
      écoulée pendant la marche, et le dit.

- [ ] **`ComfortPanel` recouvre les identifiants de ses propres boutons.** Le
      panneau pose `confort-de-lecture` sur son conteneur
      (`apps/ios/Overlearn/Child/ComfortPanel.swift:43` et `:57`) ; à
      l'exécution, les huit éléments répondent `confort-de-lecture`, et
      `bouton-taille-plus` n'existe pour personne. **La même erreur a déjà été
      rencontrée, comprise et commentée** dans
      `apps/ios/Overlearn/ThemePickerView.swift:59` — « les trois boutons
      étaient à l'écran, et `theme-dark` n'existait pour personne ». La leçon
      est écrite dans un fichier et pas appliquée dans l'autre : c'est le
      défaut à corriger, plus que l'identifiant lui-même.

- [ ] **`apps/ios/Config/Local.xcconfig` disparaît sans que git s'en
      aperçoive.** Il vit hors du dépôt, donc le nettoyage des worktrees des
      recettes I3 et I4 l'a emporté. Recréé à la main pour cette PR. Le script
      doit le reconstruire depuis le ref versionné au lieu de supposer qu'il
      existe — et cela se reproduira plus souvent maintenant que les sessions
      finies sont archivées.

- [ ] **Deux défauts d'écran vus en traversant l'app** : la boîte iOS
      « Enregistrer le mot de passe ? » se pose sur l'écran de consentement, et
      « Lire le texte complet : » s'affiche sans lien au premier rendu.

- [ ] **PR #81 et #82 reportées, sur décision d'Ibrahima du 2026-12-10** :
      « on publie comme ça, on y revient plus tard ». Les deux sont écrites,
      relues, et en **conflit** avec `main` sur `scripts/recette-android.sh` —
      #82 pose l'illustration sur l'écran de lecture Android, #81 l'avatar sur
      la carte de l'enfant. Elles restent ouvertes. **#82 a un second blocage
      qui n'est pas du code** : la Recette n'a aucune ressource illustrée, donc
      sa capture montrerait l'absence d'illustration et non l'illustration.

#### Trois lignes de ce fichier étaient fausses, recoupées avec `main`

Ce fichier avait huit PR de retard, et le retard ne se voyait pas : les lignes
périmées disaient « non fait » pour du travail fusionné. Un plan qui se trompe
dans ce sens-là fait refaire, ou fait renoncer à ce qu'on a déjà.

- [x] **A10 (réglages de l'enfant) et A11 (états vides nommés)** étaient notés
      « briefs écrits, non lancés ». Ils sont **fusionnés** : PR #102 et #105.
- [x] **« L'app Android ne branche aucune icône de lancement »** : branchée,
      PR #101 (lot O2).
- [x] **L'export de l'admin rend un vrai `.xlsx`** (PR #92, lot N1) :
      `apps/web/lib/xlsx.ts` écrit le classeur à la main, sans bibliothèque.
      La ligne « du CSV déguisé » ne vaut plus que pour **l'import**, qui reste
      en CSV — et c'est voulu, dit à l'écran avant le clic : « le CSV est celui
      qui se réimporte ».

### Nuit du 2026-12-10, seconde moitié — cinq lots fusionnés, cinq recettes vertes

- [x] **Le logo « la bulle qui parle »** (PR #98, `06ef34f`). La troisième des
      trois directions, celle qu'Ibrahima avait choisie. Le lot a trouvé un
      vrai problème au lieu de le contourner : l'indigo sur le corail donne
      **4,03 : 1**, sous le seuil AA de 4,5. Plutôt qu'inventer un indigo plus
      sombre, il a employé le token que le système donne déjà comme réponse à
      « qu'est-ce qui se pose sur du corail » — `brand.on-accent`. Trois tokens
      ajoutés, **aucune couleur nouvelle** : que des références. La barrière
      `check-logo-tokens.mjs` fait échouer la CI si une couleur change sans que
      les SVG soient régénérés. L'icône iOS vérifiée à la main : 1024 × 1024,
      type couleur 2, **aucun canal alpha** — App Store Connect refuse le
      contraire.

- [x] **`applicationId` définitif : `fr.overlearn.app`** (PR #95, `8e765ee`,
      ADR 0084). Tranché par Ibrahima le 2026-12-10. Le nom de développement
      vit désormais dans le seul type `debug`, par `applicationIdSuffix` : la
      protection devient structurelle au lieu de reposer sur une ligne qu'on
      pense à changer, et les deux installations coexistent sur l'appareil
      d'Aïda. `scripts/recette-android.sh` pilote une compilation `debug` et
      vise donc toujours `fr.overlearn.app.dev`, sans modification.

- [x] **La voix sur Android** (PR #96, `17b73da`, lot A8). Deuxième des quatre
      manques de parité comblé. `android.speech.tts.TextToSpeech` : **la voix
      est celle du téléphone, hors ligne**, et aucun fichier de voix ne porte
      de trace réseau — vérifié avant fusion, parce qu'une synthèse passant par
      un service distant serait un traceur sur des mineurs. Le surlignage suit
      un `UtteranceProgressListener`, donc la **progression réelle du moteur**
      et non une minuterie : pour un enfant dys, c'est toute la différence
      entre voir le mot qu'il entend et voir un mot approximatif.

- [x] **« Relire le texte » pendant une série** (PR #97, `09e7453`, lot A9).
      Troisième manque comblé. Le croisement avec A8 a été **trouvé par les
      lots eux-mêmes** : A8 a prévenu qu'après fusion cinq paramètres sans
      valeur par défaut casseraient l'appel d'A9, et A9 a **vérifié le diff
      avant de le croire** plutôt que d'appliquer une correction dont les
      symboles n'existaient pas chez elle. La tête a tranché que la correction
      allait à l'appel, pas à la définition : donner des valeurs par défaut à
      ces paramètres aurait permis de construire un écran de lecture **sans
      voix** sans que personne ne s'en aperçoive. La vraie voix est branchée
      dans la relecture et se tait au retour.

- [x] **La recette Android sait retirer le moteur vocal, et le rendre**
      (PR #99, `a02c525`, lot C1). Le cas « aucune voix installée » ne
      s'observe qu'en retirant le moteur, et aucun test ne peut le couvrir : la
      CI Android tourne sans émulateur (ADR 0074). La fonction de restauration
      est définie **avant** `nettoyer`, et le `trap` posé après les deux —
      bash exécute les définitions dans l'ordre, et une sortie précoce
      laisserait le moteur désactivé pour les sessions suivantes **et pour
      l'autre projet qui partage la machine**.

#### Ce que cette seconde moitié n'a pas livré

- [ ] **Aucune capture Android n'a été prise.** La machine a été libre deux
      minutes : DIPTV a redémarré son émulateur juste après le nôtre, et le
      swap est tombé à **522 Mo libres** sur 17,4 Go — le seuil exact où ce Mac
      a déjà gelé. L'émulateur du lot a été éteint, celui de l'autre projet
      laissé intact. Le guetteur qui avait autorisé le départ ne vérifiait
      qu'un **instant**, pas une durée : il exige désormais dix minutes
      consécutives de machine libre.

- [x] 2026-12-10 — **L'icône de lancement Android est branchée** (PR #101,
      lot O2). Elle ne l'était pas : le lot logo avait généré
      `ic_launcher_background/foreground/monochrome.xml` dans
      `packages/brand/generated/android/`, mais rien ne les posait dans
      `apps/android/app/src/main/res/` et le manifeste n'avait pas
      d'`android:icon` — l'app se serait installée avec l'icône par défaut
      d'Android. Trouvé par C1 **sans appareil**. Ce qui reste à retenir :
      **le contrôle de l'icône iOS avait été fait, celui d'Android oublié** ;
      une parité n'est acquise que là où on l'a vérifiée des deux côtés.

- [ ] **La Recette n'a aucune ressource illustrée**, donc la capture de la
      PR #82 montrerait l'absence d'illustration et non l'illustration. Les
      captures seules ne débloquent pas cette PR : il y faut du contenu.

- [ ] **PR #82 est en conflit avec `main`** sur `scripts/recette-android.sh`.

- [x] 2026-12-10 — **A10 (réglages de l'enfant) et A11 (états vides nommés)**
      sont fusionnés, PR #102 et #105. Cette ligne a dit « non lancés » pendant
      huit PR.

### Nuit du 2026-12-10 — six lots fusionnés, six recettes vertes

- [x] **Le repli i18n tient une base injoignable** (PR #86, `5880e28`, ADR 0079
      et 0081). Jusque-là, `loadUiStrings` levait sur une erreur de lecture et
      le site entier répondait 500 — alors que `fallback.fr.json` était déjà
      dans le bundle. Les **deux** chemins sont attrapés : l'erreur rendue dans
      `error`, et l'exception levée avant qu'un objet de réponse existe (URL
      absente, client mal construit). La valeur de retour porte `degraded`,
      pour qu'un appelant ne confonde pas une panne avec une base vide.
      Son premier test est celui qui donne leur valeur aux autres : _le repli
      embarqué n'est pas la valeur de la base, sinon ces cas ne prouvent rien_.

- [x] **Une barrière refuse un secret avant qu'il n'entre dans le dépôt**
      (PR #87, `96f5453`, ADR 0080). Posée le soir où le dépôt est devenu
      public : les barrières refusaient une couleur en dur et auraient laissé
      passer une clé d'API. Falsifiée à la main avant d'être crue — fausses
      clés Supabase et Stripe attrapées, 917 fichiers du dépôt traversés sans
      une fausse alerte. Elle **masque la valeur dans sa propre sortie** (une
      barrière qui imprime le secret dans un journal public l'a publié
      elle-même), elle dit de **révoquer** et pas seulement de retirer, et elle
      laisse passer les valeurs d'épreuve **par règle de forme, pas par liste**.
      Le crochet `pre-commit` est proposé dans `scripts/git-hooks/`, **non
      installé** : c'est la décision d'Ibrahima.

- [x] **`TACHES.md` pointé contre le code** (PR #88 et #89, `27a8e38` et
      `7e651fa`). 82 entrées ouvertes reprises une par une : **15 étaient faites
      et jamais cochées, 18 réellement ouvertes, 49 ne dépendent pas du code**
      — elles attendent la base, un tiers ou Ibrahima. On planifiait sur une
      liste trois fois trop longue. Six doublons trouvés, dont « créer le compte
      Stripe en mode test », présent **trois fois**.
      La session a aussi **décoché sa propre case** : « I4 iOS — lecture »
      disait « en attente d'audit », et elle l'avait cochée parce que la PR #62
      était fusionnée. Vérification : zéro revue, zéro commentaire. **Une fusion
      n'est pas un audit** — c'est la faute que tout le pointage corrigeait,
      retournée contre le pointage lui-même.

- [x] **Audit rétroactif d'I4** (PR #91, `4bc577d`, `docs/ios/audit-i4.md`).
      Verdict : I4 est irréprochable là où il coûtait le plus cher — **aucune
      règle métier n'est écrite en Swift**, et une règle qui aurait pu l'être a
      été signalée au lieu d'être écrite. Cinq défauts réels malgré tout, plus
      trois points mineurs.

- [x] **Trois défauts d'I4 fermés** (PR #93, `56e8168`, ADR 0083), chacun avec
      son épreuve montrée rouge puis verte.
      **D4, la seule qui touchait un enfant** : la reprise du mode enfant ne
      menait jamais à l'espace parent — c'était tenu — mais son repli était
      « Qui joue ? », _précisément_ l'écran que l'ADR 0076 avait fermé. La fuite
      s'ouvrait dans l'entre-deux : `child_for_device` qui n'aboutit pas pendant
      que la liste répond, l'ordinaire d'un téléphone qui entre en tunnel —
      l'enfant voyait la fratrie et jouait sous un autre prénom, sans code.
      Le correctif ne rafistole pas le repli : **il change ce que la fonction
      répond**. Le booléen était le défaut, parce que « ça a marché ou non »
      écrasait deux échecs sans rien en commun. Quatre cas nommés, et la vue en
      tire un écran. L'épreuve refuse le sélecteur **et** vérifie que le
      marqueur survit, sinon la correction d'une fuite en ouvrait une autre.
      D1 (un bouton étiqueté avec un titre d'écran) et D5 (les bornes du confort
      recopiées en Swift sans barrière) sont fermés aussi.
      **D2 et D3 restent ouverts** : l'état d'« Écouter » sur deux lectures
      enchaînées et les mots inatteignables par VoiceOver et au clavier
      demandent une oreille et un lecteur d'écran sur un appareil.

- [x] **L'export d'administration rend un vrai `.xlsx`** (PR #92, `6571d4b`,
      ADR 0082). La donnée était déjà bonne ; c'est le format qui cassait —
      Aïda n'est pas développeuse, et un CSV ouvert par double-clic dans Excel
      français abîme les accents, convertit un identifiant de dix-huit chiffres
      en notation scientifique et lit `-5` comme une soustraction. Vérifié avec
      un lecteur qui n'emploie rien de ce dépôt (`zipfile` et `xml.etree`) :
      identifiants et zéros de tête restent du texte, les dates sont des dates.
      Le lot a trouvé une distinction que le brief n'avait pas vue : **un
      en-tête de CSV est une clé technique que l'import doit reconnaître, un
      en-tête de classeur est une phrase pour Aïda** — les deux ne peuvent pas
      être le même texte. Le CSV est inchangé.

- [x] **Le corpus anglais est complet** (PR #90, `cf2865a`). Six clés sur 1 111
      retombaient sur le français : `billing.ios.readOnly`, `licences.title`,
      `licences.intro`, `licences.menu`, `staff.onWeb.title`, `staff.onWeb.body`.
      Et une septième, **`error.offline`, n'existait dans aucune langue** : le
      repli i18n posé la même nuit sert le français embarqué quand la base
      tombe, mais rien ne permettait de le dire à l'utilisateur.
      La barrière `check-i18n-en` refuse désormais une clé qui perd son anglais,
      avec une sortie nommée `[anglais en attente]` pour une traduction qui
      appartient à Aïda — **et elle refuse aussi la marque quand l'anglais
      existe**, pour qu'une porte de sortie ne devienne pas un déchet.

- [ ] **Le bandeau hors ligne du site** : `error.offline` est en base, et
      **rien ne l'affiche encore**. Sans cet écran, le repli i18n fonctionne
      sans pouvoir s'annoncer, et la page a l'air normale alors qu'elle est
      vieille de quelques heures.

- [ ] **Ce qui attend Ibrahima, et que ni moi ni aucune session ne peut faire** :
      les codes de récupération Vercel en clair dans
      `~/ClaudeScratch/over-learn/2026-11-08/` depuis un mois (non lus, non
      touchés — des codes effacés avant d'être dans un gestionnaire ne se
      récupèrent pas) ; l'installation ou non du crochet `pre-commit` ;
      le compte Stripe en mode test ; et **les cinq décisions du dépôt App
      Store** (`docs/ios/depot-app-store.md` § 0), dont deux sérieuses : **seule
      la Quatrième a du contenu publié** alors que l'application propose du CP
      à la Terminale (rejet 2.1 quasi certain), et **tout vit encore sur
      Recette**, clé publiable embarquée comprise — une application distribuée
      qui parle à la base de test y met de vraies familles.

- [ ] **L et M Android — illustration et avatar** (PR #82 et #81, ouvertes).
      Le code est vert : `quality`, `database`, `e2e` et `android` passent sur
      la tête des deux branches, `assembleDebug` comprise. **Les captures et
      `connectedDebugAndroidTest` manquent**, et les deux lots le déclarent
      dans leur PR. Ce n'est pas un partage d'appareil mal négocié : trois
      émulateurs sont morts le 2026-12-09 au soir sur une machine à 102 Mo de
      RAM libre et 8 Go de swap, pendant que quatre sessions d'un autre projet
      compilaient du natif. Deux projets natifs ne tiennent pas ensemble sur
      16 Go. **À reprendre quand la machine est libre** — c'est le rendu à
      l'écran, et c'est là que les erreurs de ces deux lots se verraient.

- [x] **Le dépôt est passé en public** (fait le 2026-12-09). Le quota mensuel
      d'Actions du plan Free est tombé à zéro entre 20:46 et 21:11 UTC, après
      191 exécutions dans le mois à environ huit minutes chacune. GitHub a
      alors refusé de **démarrer** le job `marqueur` — trois secondes, aucune
      étape, aucun journal lisible, et une annotation sur le contrôle pour
      seule explication. Sur un dépôt privé, les minutes sont comptées ; sur un
      dépôt public, elles sont gratuites et illimitées. Ibrahima a choisi
      public plutôt que de payer, en connaissance de ce que ça coûte.
      **Vérifié avant de basculer**, parce que rendre un dépôt public expose
      tout son passé : les 3 473 blobs des 408 commits ne contiennent aucun
      JWT, aucune clé Supabase, Stripe, GitHub ou Google, aucune clé privée —
      seulement des valeurs d'épreuve nommées `FAUSSE_VALEUR_D_EPREUVE`. Aucun
      `pull_request_target` ni `workflow_run`, les deux déclencheurs par
      lesquels une PR venue d'un fork vole les secrets d'un dépôt public.
      Aucun `set -x`. Le mot de passe et le code du compte de fumée sont
      masqués avant tout usage.
      **Le coût accepté, et il est définitif** : les adresses personnelles
      d'Ibrahima sont dans vingt commits et deviennent moissonnables. Les
      effacer demanderait de réécrire les 408 commits.
      **Ce qui change pour la suite** : un secret commité par mégarde est
      désormais récupéré par des robots en quelques minutes. Les barrières de
      la CI refusent les couleurs et les textes en dur, pas les secrets — une
      barrière anti-secret avant commit reste à écrire.

- [x] **Barrière d'empreintes de la recette Android** (fait le 2026-12-09)
      (branche `claude/recette-empreintes`, PR #80). Deux captures identiques à
      l'octet près sont désormais refusées, comme côté iOS.
      **La mesure a précédé l'écriture, et elle a changé le lot** : deux
      captures du même écran à 65 secondes d'écart diffèrent déjà, non par
      l'horloge mais par les barres du réseau mobile, qui changent de teinte
      seules sur 45×32 pixels. Une barrière posée sans figer la barre d'état
      aurait crié au loup à chaque exécution, et aurait été débranchée en deux
      jours. Le mode démo du système fige horloge, batterie, wifi, réseau et
      notifications ; les deux sens sont prouvés.
      **Un défaut introduit puis rattrapé dans la même PR** : le `trap` de
      nettoyage appelait une fonction définie trois cents lignes plus bas. Sous
      `set -Eeuo pipefail`, une sortie précoce tuait le nettoyage **avant**
      l'effacement du compte éphémère — un compte de test serait resté dans la
      Recette, ce que ce piège existe précisément pour empêcher. Reproduit en
      banc, corrigé, reprouvé dans l'autre sens.
      **L'émulateur est emprunté, pas à nous** : le réglage `sysui_demo_allowed`
      est rendu à sa valeur d'avant, et seulement si ce passage l'a écrit. La
      première version détruisait un réglage jamais posé.
      **Non livré** : la barrière n'a pas encore tourné dans un parcours
      complet, et le format rendu par `settings get` sur une clé jamais posée
      n'a pas été relu sur l'appareil (les deux formes plausibles sont
      traitées).

- [x] **K iOS — l'avatar sur les cartes** (fait le 2026-12-09) (branche
      `feat/k-avatar-ios`, PR #79, brief recopié dans
      `docs/brief-k-avatar-ios.md`). Les cartes d'enfant dessinent l'avatar que
      la base rend depuis le lot J, sans second appel.
      **La preuve est mesurée, pas regardée** : sur « Qui joue ? », Lina, qui a
      un avatar, compte 44 couleurs distinctes dans son cadre ; Noé, qui n'en a
      pas, en compte 7. Les couleurs sont quantifiées à huit niveaux par canal
      et le fichier de preuve énonce la règle — le compte de Lina doit être
      strictement supérieur. Douze captures, douze empreintes distinctes,
      chaque jumelle claire/sombre à moins de 10 % du poids de l'autre : aucune
      n'est un écran de chargement pris trop tôt.
      **Un défaut déclaré, pas masqué** : deux captures du parcours
      (`modifier-un-enfant`, `supprimer-un-profil`) étaient octet pour octet
      identiques, à cause d'un `scrollTo` qui ne déplace rien sur un écran qui
      tient entier. Le lot l'a trouvé seul, l'a diagnostiqué et l'a déclaré
      hors de son périmètre plutôt que de mêler une correction de parcours à
      une PR d'avatar. **À reprendre dans le prochain lot iOS.**

- [x] **A6 Android — passe design** (fait le 2026-12-09) (branche
      `claude/android-a6-design`, PR #77). Une barrière de plus dans
      `pnpm guards` : `check-android-accent.mjs`.
      **Ce qu'elle a compris** : Material 3 peint avec `colorScheme.primary` —
      le corail — tout ce qui n'a pas reçu de couleur explicite. Une barre
      d'avancement posée sans paramètre de couleur devient donc un second
      aplat d'accent, sans que personne n'ait écrit une seule couleur. La
      barrière exige que chaque `LinearProgressIndicator` nomme `color` et
      `trackColor` : elle refuse seulement le silence, qui vaut corail, et elle
      écrit ce qu'elle ne voit pas.
      **Falsifiée avant d'être acceptée** : un indicateur silencieux la fait
      sortir en 1, avec le fichier, la ligne et le token à employer.
      **Reste à trancher avec Aïda** : la couleur de remplacement de la barre
      d'avancement — elle ne s'invente pas.

- [x] **I9 iOS — ce que l'app fait quand le réseau tombe** (fait le 2026-12-09)
      (branche `feat/i9-hors-ligne`, PR #76). Tableau écran par écran de ce qui
      survit à une panne, et de ce qui s'affiche à la place.
      **Un vrai défaut de latence trouvé** : `PostgrestClient` avait
      `retryEnabled = true` — trois reprises avec attente de 1, 2 puis 4
      secondes sur les lectures échouées. Avec le délai de dix secondes par
      requête, un appareil hors ligne attendait jusqu'à **47 secondes** avant
      de dire quoi que ce soit, là où les écritures répondaient en dix.
      Désactivé, et la contrepartie est écrite : on perd la reprise silencieuse
      après un 503 passager.
      **Un choix assumé** : aucun bouton « réessayer » sur l'envoi d'une
      réponse. Rejouer une écriture dont on ignore l'issue peut compter deux
      fois.

- [x] **J — l'avatar des cartes vient de la base** (fait le 2026-12-09)
      (branche `feat/j-avatar-cartes`, PR #78, migration
      `20261209190000_children_for_device_avatar.sql`). `children_for_device()`
      et `child_for_device(uuid)` rendent désormais `avatar` (le choix stocké)
      et `avatar_shapes` (les formes des pièces portées et publiées).
      **Le filtre `status = 'published'` est explicite, et la raison est
      écrite** : la politique `avatar_items_write_staff` est `for all`, donc un
      compte à la fois famille et équipe — celui d'Ibrahima, celui d'Aïda —
      verrait par sa RLS d'écriture les pièces en brouillon, et sa carte
      dessinerait une pièce que personne d'autre ne voit. Ce qui est montré ne
      doit pas dépendre de qui tient l'appareil.
      Les deux fonctions restent `security invoker`, avec `search_path` vide et
      `parent_id = auth.uid()` **dans le corps** (ADR 0055) : la RLS seule
      laisserait un compte d'équipe lire tous les enfants.
      **Le piège à connaître** : `avatar_shapes` est indexée par **clé de
      pièce**, pas par catégorie. Un décodeur qui suppose la catégorie passe
      des tests verts sans rien dessiner.

- [x] **A5 Android — recette du parcours enfant** (fait le 2026-12-09)
      (branche `claude/android-a5-recette`, PR #70).
      **Une capture livrée était un écran de chargement** : 22 612 octets
      contre 136 300 pour sa jumelle claire. Corrigé à la cause, pas sur le
      fichier — le parcours attend maintenant la disparition du voyant de
      chargement, et compare le poids des jumelles : sous 40 %, il alerte.
      « Une capture beaucoup plus légère que sa jumelle est une capture prise
      trop tôt. »

- [x] **I8 iOS — l'illustration dans Cours** (fait le 2026-12-09) (branche
      `feat/i8-illustration`, PR #75). L'écran de lecture affiche l'illustration
      de la ressource. Un échec de chargement se rend comme une **absence** :
      le texte reste lisible, aucun message d'erreur.

- [x] **H — `resource_detail`, la règle de publication en base** (fait le
      2026-12-09) (branche `feat/h-illustration`, PR #74, migration
      `20261209170000_resource_detail.sql`, brief recopié dans
      `docs/brief-h-illustration.md`). Deux règles produit qui vivaient en
      TypeScript rentrent dans Postgres : la fenêtre de publication et la
      jointure du média. « Une illustration affichée selon un filtre recopié
      est pire qu'une illustration absente. »
      **Une fonction nouvelle, choisie par élimination** : pas `child_library`
      (l'illustration ne paraît qu'à la lecture), pas `resource_pages` (trois
      clients dépendent de la forme de son tableau). Ce que la base ne fait
      **pas** est écrit : elle ne signe pas l'adresse de l'image.
      **Le test valide sa propre amorce** : la ressource publie texte et image,
      puis dépublie l'image, parce que la garde OL031 interdit de publier un
      texte dont l'illustration est en brouillon. Une treizième assertion
      vérifie que cet état reste atteignable — si une migration future
      l'interdisait, le test cesserait de prouver quoi que ce soit, et cette
      ligne l'apprendrait mieux qu'un vert trompeur.

- [x] **I7 iOS — tout ce que le dépôt App Store demande et qui ne passe pas par
      Apple** (fait le 2026-12-09) (branche `feat/i7-depot`, PR #72, brief
      recopié dans `docs/brief-i7-ios.md`). **Rien n'a été branché chez Apple** :
      aucun compte, aucune fiche, aucun certificat, aucun identifiant saisi
      (ADR 0054, et la règle du projet sur les tiers). Le lot ne dépose pas : il
      fait du dépôt une demi-heure de travail au lieu d'une soirée de
      découverte. Règle de numéro de build, options d'export sans identifiant ni
      téléversement automatique, archive non signée réussie, clés d'usage
      vérifiées **dans les deux sens** (aucune exigée par le code, aucune
      déclarée), captures aux deux tailles obligatoires, mode d'emploi en neuf
      étapes et **cinq décisions chiffrées qui reviennent à Ibrahima**
      (`docs/ios/depot-app-store.md`).
      **L'iPad a été regardé, pas seulement compté** : la mise en page tient,
      environ 50 caractères par ligne, sous les 65 de la charte, parce que le
      gabarit plafonne et centre la colonne. Réserve écrite : sur 13 pouces le
      tiers inférieur est vide quand le contenu est court — à trancher avec Aïda.
      **Un faux vert trouvé et expliqué** : `ready_for_review` emporte la tête
      que la PR avait quand l'événement part. Pousser puis cliquer « prête »
      dans la même seconde laisse le commit de tête avec une seule exécution
      **sautée**, et la PR s'affiche verte parce qu'un job sauté compte comme
      neutre. La règle est écrite dans `.github/workflows/ci.yml` : passer en
      « prête » d'abord, pousser ensuite, et vérifier que l'exécution porte la
      tête (`gh run list --json headSha`). Le filet existait un cran plus loin —
      le déploiement relance la CI quand l'arbre fusionné n'est pas celui qui a
      été vérifié — donc le trou coûtait un `main` rouge, pas une livraison non
      vérifiée.

- [x] **I6 iOS — passe qualité** (fait le 2026-12-09) (branche `feat/i6-qualite`,
      PR #68, brief recopié dans `docs/brief-i6-ios.md`). Les quatre écarts de
      parité trouvés par l'audit sont fermés, et les six écarts assumés sont
      écrits dans `docs/ios/parite.md` § 6 bis : un écart non écrit est un
      oubli, c'est pour ça que ce document existe.
      **Les barrières de la charte lisent désormais le Swift** : couleur en dur,
      taille de police, règle dys (ni justification, ni italique, ni capitales)
      et propriété physique. Elles tenaient jusque-là par discipline seule.
      **Le parcours d'accessibilité a trouvé deux vrais défauts de mise en page**
      en taille XXL, corrigés, avec le test qui les retient. Les tests vérifient
      que chaque bouton porte un libellé lu, qu'aucun n'est sous 44 points, et
      que les crans du confort se disent en mots.
      **Une revue humaine n'est pas une barrière** : la règle sur les tailles
      ignorait les nombres d'espacement au motif qu'ils étaient « rares et déjà
      couverts par la revue ». Comptés plutôt que supposés : cinq nombres dans
      tout le Swift applicatif, **tous égaux à zéro** — un zéro n'énonce aucune
      valeur de charte. La règle exige maintenant un token dès qu'un nombre non
      nul sert de marge, de rayon, d'écart ou d'épaisseur, et elle a été mise en
      échec six fois avant d'être crue.
      `PrivacyInfo.xcprivacy` relu contre ce que l'app fait, et
      `docs/ios/depot-app-store.md` ouvert. Aucune migration.

- [x] **A4 Android — l'onglet Cours** (fait le 2026-12-09) (branche
      `claude/android-a3b-lecteur`, PR #66, brief recopié dans
      `docs/brief-a4-android.md`). Bibliothèque, filtres, et un seul lecteur
      paginé pour les textes et les leçons. Kotlin ne découpe aucun texte en
      pages, ne compte aucune page lue et ne borne aucun réglage de confort :
      `child_library`, `resume_reading`, `resource_pages`,
      `record_reading_progress` et `set_reading_preferences` portent tout.
      **Le lot a trouvé un défaut que l'audit n'avait pas vu** : le lecteur
      échouait sur toutes les ressources, et les tests `:core` passaient parce
      qu'ils encodaient la forme supposée au lieu de celle que la fonction SQL
      rend — `heading` et `body` sont des chaînes, la cascade de langue étant
      faite en SQL (on ne peut pas paginer d'abord et choisir la langue après).
      Les décodeurs voisins, relus dans la foulée, en ont livré deux autres,
      dont un qui aurait disparu en silence (`resume_reading` ne rend pas
      `level_code`, et une reprise absente n'est pas une erreur affichée). Les
      tests portent désormais le JSON brut.
      **Les licences suivent les polices dans l'APK** : les quatre textes OFL en
      `res/raw`, un écran de l'espace parent qui les affiche comme sur iOS, et
      un test qui échoue si l'un manque, est vide ou n'est pas l'OFL. Un fichier
      Markdown dans le dépôt ne suit pas une copie distribuée.
      Recette réelle sur émulateur, enfant en Quatrième, 23 captures.

- [x] **I5 iOS — progression, badges et avatar** (fait le 2026-12-09) (branche
      `feat/i5-progression`, PR #65, brief recopié dans `docs/brief-i5-ios.md`).
      Progression (`child_metrics`, « À revoir »), badges, éditeur et rendu de
      l'avatar, message du jour, et le pont que I4 avait laissé : **« Passer aux
      questions » depuis la fin d'un texte**. Aucune migration ; les chiffres,
      les badges et la série viennent de la base, rien n'est recalculé en Swift.
      Deux apports au-delà du brief : une **barrière de CI « avatar-vocabulaire »**
      (`scripts/check-avatar-shapes.mjs`) qui compare les formes dessinées par le
      web et par iOS — une pièce publiée par Aïda pouvait s'afficher sur le web et
      laisser un trou sur iOS, sans erreur et sans test qui tombe ; et les icônes
      **lues** dans le paquet lucide puis rendues en PDF vectoriel
      (`scripts/ios-icones.mjs`), donc impossibles à faire diverger du web, licence
      ISC embarquée avec elles. 30 captures, 33 tests locaux.

- [x] **A3b Android — lecteur d'exercice** (fait le 2026-12-09) (branche
      `claude/android-a3b-lecteur`, PR #63, brief recopié dans
      `docs/brief-a3b-android.md`). La série se lit par
      `practice_session_view` : Kotlin ne choisit pas les types de questions,
      ne conclut pas qu'une question est réglée et ne cherche pas la question
      en cours. `settled` et `max_tries` sont décodés **sans valeur de repli** —
      un repli recréerait côté client la règle que la migration vient
      d'enlever. Cinq états nommés (attente, question, retour, fin, échec),
      l'explication montrée **seulement** une fois la question réglée, la bonne
      réponse lue par `settled_exercise_answer` (un `null` est un cas normal),
      le saut porté par la base (`p_skip_if_unpublished`), et la fin de série
      avec les chiffres de `child_metrics`.
      **Une série se reprend, elle ne se refait pas** : une recréation de
      l'activité (thème sombre, rotation, mort du processus) rouvrait une
      DEUXIÈME série en base et renvoyait l'enfant à la question 1. Le mode
      enfant retient l'identifiant de la série et appelle `reprendre` ; il ne
      l'oublie qu'au moment où un geste demande une série neuve.
      Recette complète sur l'émulateur avec un enfant **en Quatrième**, seul
      niveau qui a des questions publiées en Recette : série du jour et série
      par matière jouées jusqu'à l'écran de fin, captures claires et sombres
      dans `docs/screens/android/a3b/`. 85 tests `:core`, 50 tests Compose.

- [ ] **I4 iOS — lecture** (branche `feat/i4-lecture`, brief recopié dans
      `docs/brief-i4-lecture.md`). **En attente d'audit.**
      Onglet « Cours » (`child_library`, filtres rendus à la base), lecteur
      paginé pour les **deux** types de ressource dans le même écran
      (`resource_pages`), reprise sur `last_page`, avancement noté une fois par
      page et par visite (`record_reading_progress`, échec avalé comme sur le
      web), confort de lecture complet — taille, interligne, espacement,
      vitesse, police — enregistré sur le profil (`set_reading_preferences`,
      bornes en base), appui sur un mot, « Écouter » avec `AVSpeechSynthesizer`
      (voix du système, **rien ne sort de l'appareil**) et mot surligné depuis
      le `NSRange` que le synthétiseur annonce.
      **Une porte fermée au passage, la même qu'Android** : le mode enfant
      vivait en mémoire dans `ParentFlowView`, donc une application tuée par
      iOS ramenait l'enfant à « Qui joue ? » **sans code**. Il reprend
      maintenant au lancement, sur le marqueur du Trousseau, avec le profil
      **relu** auprès de la base (ADR 0076).
      **Une logique trouvée et NON écrite en Swift** : l'illustration d'une
      ressource demanderait de recopier la fenêtre de publication que le web
      pose en TypeScript. Proposée en SQL (« PR H » dans
      `docs/ios/logique-a-deplacer.md`), et l'illustration manque donc sur iOS.
      **272 tests `swift test`** (245 avant le lot), un XCUITest de captures
      nouveau.
      **Recette jouée sur la base de Recette** le 2026-12-09, deux comptes
      éphémères effacés en cascade (`docs/recette-i4-ios-2026-12-09.md`). Elle a
      trouvé un défaut que le montage d'écran ne pouvait pas montrer : les
      paragraphes d'un texte (`\n\n`) se touchaient, faute d'une coupure de
      ligne dans la rangée qui passe à la ligne. Corrigé dans le lot. **Ni la
      voix ni le surlignage ne sont prouvés** : une session pilotée n'entend
      pas le simulateur.
      — au 2026-12-10, il reste : l'audit lui-même. La PR #62 est bien fusionnée
      le 2026-12-09, mais elle porte **zéro revue et zéro commentaire**, et aucune
      entrée de ce fichier ne consigne un audit I4 : la fusion ne prouve pas la
      relecture. La voix et le surlignage restent non prouvés, comme dit ci-dessus.

- [x] 2026-12-09 — **Correctif PR G : l'ordre des questions ne se tire plus
      au sort** (branche `fix/pr-g-ordre-des-questions`, PR #64, fusionnée).
      `practice_session_view` départageait par `id`, c'est-à-dire par un
      `gen_random_uuid()` : des questions écrites dans la même transaction —
      ce que fait `content_import` pour tout un lot — étaient servies dans
      l'ordre d'un tirage. L'ancien chemin du web triait sans départage et
      Postgres rendait l'ordre d'insertion : l'ordre voulu tenait par accident,
      et PR G a remplacé l'accident par un tirage. `main` est devenu rouge à la
      fusion d'A3a (exécution 48258593405, « 2 failed, 166 passed » dans
      `14b-revue-phase-d`), sur une arborescence web inchangée.
      Nouvelle migration `20261209150000` (on ne modifie pas une migration
      appliquée) : `order by created_at, code, id`, `code` étant la clé
      éditoriale d'Aïda. `listExercises` suit le même ordre, le semis donne à
      chaque exercice son instant et son code, et `C6_question_order.sql`
      oppose les deux clés — uuids à contre-sens des codes, le code doit
      gagner. CI verte, **168 passed**.
      **Décision laissée à Aïda** : un ordre qu'elle rangerait elle-même (une
      colonne de position dans l'admin) est un choix de produit, pas une
      réparation.

- [x] **A3a Android — mode enfant** (fait le 2026-12-09) (branche
      `claude/android-a3a-mode-enfant`, brief recopié dans
      `docs/brief-a3a-android.md`). Accueil de l'élève avec l'exercice du jour
      et son état « déjà fait » (`daily_exercise`), choix d'une matière avec le
      **mur d'accès enfant — ni prix ni bouton d'achat**, test de positionnement
      proposé **seulement s'il existe pour le niveau**, page d'aide, sortie du
      mode enfant par le code parental.
      **Un défaut de sécurité trouvé sur l'appareil, pas en relisant** : le
      bouton retour mettait bien l'application en arrière-plan (règle 2 de
      l'ADR 0072), mais Android tue les applications en arrière-plan — au
      relancement, l'enfant retrouvait « Qui joue ? », c'est-à-dire qu'il
      **sortait du mode enfant sans jamais taper le code**. Qui joue est
      désormais un **état de l'appareil** (`DataStore`), pas un état d'écran,
      et seul l'**identifiant** du profil y est enregistré : ni prénom, ni
      niveau. Amendement écrit dans l'ADR 0072.
      La recette se **reconnecte avant la suppression du compte** : le serveur
      exige une session fraîche pour `delete_account`, et le parcours dure
      maintenant un quart d'heure.
      Captures clair et sombre sous `docs/screens/android/a3a/`.
      **Non prouvé sur l'appareil, faute de contenu publié en Recette** : le
      mur d'accès, une matière jouable, le test de positionnement et l'exercice
      du jour en contenu — tous couverts par les tests Compose, aucun par la
      recette.

- [x] **A2 Android — espace parent** (fait le 2026-12-09) (branche `claude/android-a2-espace-parent`,
      brief recopié dans `docs/brief-a2-android.md`). Mise en route
      (consentement horodaté avec la version acceptée, code parental), profils
      enfants avec la limite **tenue par SQL**, « Qui joue ? », verrou parental,
      réglages du compte, abonnement **en lecture seule**, et **suppression du
      compte depuis l'application** avec sa cascade vérifiée côté serveur.
      **Les polices Fraunces et Lexend sont livrées** : rendues en TTF depuis
      les WOFF2 du dépôt par `scripts/polices-android.py`, aucun téléchargement,
      axes variables pilotés (Fraunces a pour défauts `wght 900` et `opsz 9`,
      qui donnaient du très gras dessiné pour du 9 points).
      **Quatre défauts trouvés sur l'appareil, pas en relisant** : l'action
      passait sous le bas de l'écran dès que la liste des niveaux était longue ;
      une session dont le compte avait été supprimé ailleurs laissait
      l'application sur une impasse sans sortie ; un changement de thème (donc
      une rotation) renvoyait le parent au début de sa navigation ; et les
      étiquettes de test d'une boîte de dialogue n'étaient pas exportées, la
      boîte vivant dans une autre fenêtre. Les quatre sont corrigés et tenus par
      des tests ou par la recette.
      **Dette pour A7** : l'écran « À propos » doit porter les licences OFL des
      deux polices ; et il manque une clé `common.retry` dans `ui_strings` —
      l'écran d'impasse n'offre donc que « Se déconnecter », pas « Réessayer ».
- [x] 2026-12-09 — **I3 livrée : l'entraînement de l'enfant sur iOS, en trois
      lots** (PR #54 et #56 fusionnées, lot C en attente d'audit).
      Les cinq écrans du brief : l'accueil enfant avec l'exercice du jour et son
      état « déjà fait » (`daily_exercise`), la série des trois types avec
      `record_attempt` — le verdict, le plafond d'essais et l'explication
      viennent du SERVEUR, jamais de Swift —, le choix de matière avec le mur
      d'accès enfant (ni prix ni bouton d'achat), le **test de positionnement**,
      qui n'avait aucun écran et dont les exercices dormaient publiés en base,
      la page d'aide (119 / 3114 / 15 appelables, rien de journalisé, aucune
      porte parentale, comme le web), et la sortie du mode enfant par le code.
      **245 tests `swift test`** (70 avant I3), deux XCUITests nouveaux, 88
      captures clair et sombre (`docs/screens/ios/i3/`).
      **Recette réelle** jouée contre la Recette avec deux comptes éphémères
      effacés en cascade : `docs/recette-i3-ios-2026-12-09.md`, onze gestes.
      **Trois défauts trouvés en chemin** : un `accessibilityIdentifier` posé
      sur un CONTENEUR SwiftUI écrase celui de tous ses descendants (défaut réel
      de VoiceOver, pas seulement des captures) ; trois tests de suppression de
      compte dataient d'avant les défauts D2/D5 et attendaient un dialogue qui
      ne peut plus s'ouvrir ; le script de captures recopiait des images
      périmées restées dans le conteneur du lanceur.
      **Non livré, et pourquoi** : la couleur par matière de la maquette (pas
      dans les tokens exportés vers Swift, et `CLAUDE.md` interdit d'en
      inventer une) ; la traduction d'un score de positionnement en niveau
      suggéré (décision d'Aïda — l'écran dit donc ce qui NE change pas) ;
      l'avatar, les badges et la série de jours (I5) ; l'onglet « Cours » et la
      reprise de lecture (I4).

- [x] 2026-12-09 — **A1 Android livré : le projet Gradle, le thème, l'i18n, la
      session et la CI** (branche `claude/android-a1-fondations`).
      `apps/android` avec ses deux modules (`:core` Kotlin pur, `:app` Compose),
      `Tokens.kt` et `fallback.fr.json` lus par LIEN symbolique, palette
      Material 3 **remplacée** et non étendue, textes lus dans `ui_strings`
      (repli embarqué → cache → base, par tranches de 500 avec contrôle de
      troncature), session dans un coffre Keystore AES-256-GCM (jamais les
      préférences en clair de `supabase-kt`), connexion et déconnexion, thème
      Automatique / Clair / Sombre dans un `DataStore`, job `android` dans la CI
      filtré par chemin. **37 tests `:core` verts** (23 vecteurs ICU, 14
      typographie) et **8 tests Compose instrumentés verts** sur l'AVD
      `Pixel7_36`. Recette complète passée : compte parent éphémère créé dans la
      Recette, connexion DANS l'application, captures clair et sombre
      (`docs/screens/android/a1/`), compte effacé en cascade dans la même
      exécution (`scripts/recette-android.sh`). **Non livré : les polices
      Fraunces et Lexend** — le dépôt n'a que des `.woff2`, qu'Android ne lit
      pas, et aucun convertisseur n'est sur le poste ; la famille système tient
      la place, dans un seul fichier (`ui/theme/Polices.kt`).
      **Trois découvertes à connaître** : une apostrophe dans le chemin du dépôt
      casse TOUS les tests Gradle (fichier d'arguments de la JVM) et les sorties
      de build sortent donc du dépôt sur ce poste ; la nomenclature Compose est
      épinglée à 2026.06.01, les suivantes exigeant AGP 9 ou l'API 37 ; et le
      groupe `androidx.lifecycle` est épinglé pour la même raison.

- [x] 2026-12-09 — **A0 Android livré : huit ADR (0067 à 0074) et
      `docs/android/depart.md`** (plan : `docs/plan-android.md`, brief recopié
      dans `docs/brief-a0-android.md`). Documentation seule : aucun projet
      Gradle, aucun SDK, aucun émulateur. Disposition du dépôt (`apps/android` + module `core`, l'équivalent Kotlin d'`OverlearnKit`), `minSdk 26`,
      `supabase-kt` 3.9.0 avec ses six écarts par rapport à `supabase-swift`,
      Compose + `ViewModel` + coroutines sans cadre tiers, stockage de session
      dans le `Keystore`, verrou parental et mode enfant avec les six règles du
      bouton retour, tests (JUnit 5 + Compose UI), et un job Android sur Linux
      avec les six points d'accrochage dans `ci.yml`. **Deux écarts assumés par
      rapport au brief** : `EncryptedSharedPreferences` refusé (déprécié, sans
      version suivante, et c'est la couche qui porte l'authentification), et
      pas de signature des drapeaux d'appareil (ADR 0050 l'a refusée avec un
      argument qui vaut ici). **Trois questions pour Ibrahima** : le marqueur de
      CI ne peut pas accueillir le job Android sans amender l'ADR 0056 ; les
      barrières « rien en dur » ne couvrent ni `.kt` **ni `.swift`** ; et les
      App Links demandent un `assetlinks.json` sur le domaine.
- [x] 2026-12-09 — **`fumee` était rouge depuis cinq exécutions, et le défaut
      était dans le test** (PR #50, `7a2e732` ; exécution de recette
      48208298873 **verte, `fumee` comprise**). Le message accusait la limite de
      profils d'un compte qui venait d'être créé et n'avait aucun enfant.
      **Rien de ce qui a été fusionné cette nuit ne touche le web** : entre
      `89e4e4e` et `64f91cc`, `apps/web/` et `supabase/` ne bougent pas, seul le
      jeton de couleur C4 change. La cause : `signIn` clique sur « Se
      connecter » et rend la main aussitôt — il est partagé avec la suite
      `e2e`, où des tests veulent rester sur `/connexion` pour y lire un refus,
      donc il ne peut pas attendre une destination. L'instruction suivante est
      un `goto`, qui abandonne la requête en vol ; `signInAction` est posté par
      `useActionState`, donc un `fetch` que rien ne protège. Sans cookie de
      session, la page demandée renvoie sur `/connexion` : ni titre « Code
      parental », ni lien « Ajouter un enfant ». Les 28 secondes observées sont
      exactement ce chemin. Trois changements, aucun code applicatif : attendre
      d'avoir quitté `/connexion` ; un message d'échec qui **lit** l'adresse, le
      titre, le compteur et l'alerte OL002, chacun avec son propre délai de deux
      secondes pour ne pas manger celui du test ; et un ménage d'avant qui ne
      rend plus la main en silence quand il n'a pas atteint la liste. **La
      leçon** : un message d'échec qui affirme une cause qu'il n'a pas lue
      envoie chercher le défaut là où il n'est pas — cinq exécutions durant.
- [x] 2026-12-09 — **Seconde recette I2 sur simulateur, #41 fusionnée**
      (`95b3781`). Onze gestes sur onze, trois comptes éphémères tous effacés,
      suppression du compte depuis l'application éprouvée jusqu'à la cascade :
      le nettoyage a reçu `{"code":404,"error_code":"user_not_found"}`, preuve
      que la racine avait disparu. Relevé : `docs/recette-i2-ios-2026-12-09.md`,
      chaque geste avec attendu, observé et capture, et deux points
      explicitement **non vérifiés** (contenu de `account_deletion_events`,
      cascade table par table) faute de la clé du projet.
- [x] 2026-12-09 — **Les quatre défauts de cette recette, corrigés** (PR #47,
      `64f91cc`). **D2** : les trois conditions que le client connaît (case,
      mot recopié à la casse, code bien formé) sont vérifiées **avant**
      d'ouvrir la boîte iOS — faire confirmer une action déjà condamnée apprend
      au parent que la confirmation ne veut rien dire, et c'est l'écran que
      regarde un relecteur de l'App Store (5.1.1(v)). Les gardes de la base ne
      bougent pas. **D5** : le refus s'affiche **dans la carte**, au-dessus du
      bouton, par une clé `deletionErrorKey` tenue à part de `errorKey` et qui
      ne touche pas à `messageTick` ; la zone sensible est tout en bas de
      Réglages, et un message parti en haut de l'écran n'existe pas. **D6** :
      `404 user_not_found` au nettoyage se lit comme un succès. **D7** : le
      script remet le trousseau du simulateur à plat avant d'installer — un
      jeton laissé par une exécution précédente désarmait la connexion
      automatique et faisait commencer la recette sur un refus. **Et D1 est
      expliqué** : le « rien ne se passe » de la première recette était
      `OL004` (`require_fresh_login(300)`), dont le message partait en haut
      d'un écran qu'on ne voyait pas ; reproduit ce soir, il s'affiche
      maintenant à côté du bouton « Me reconnecter maintenant ». Trouvé en
      éprouvant le lot : fermer l'onglet du terminal envoie `SIGHUP`, que le
      `trap` ne listait pas — le compte éphémère survivait. `HUP` ajouté, et
      `RECETTE_COMPTE_A_EFFACER=<uuid>` efface un compte nommé puis s'arrête.
- [x] 2026-12-09 — **Brief I3 enregistré avant la moindre ligne** (PR #48,
      `88a53d5`, `docs/brief-i3-ios.md`) : demande d'Ibrahima verbatim,
      périmètre d'I3 tiré de `docs/plan-ios.md`, et les règles du lot. La
      session de travail I3 est proposée, pas démarrée : l'application refuse
      d'ouvrir une session depuis un tour lancé par un événement automatique.

- [x] 2026-12-08 — **I2 lot 3 — C4 et le compte éphémère des recettes iOS**
      (branche `claude/ios-i2-espace-parent-993707`, PR #41, laissée en
      brouillon). (1) **C4 corrigé des DEUX côtés par un seul jeton** :
      `subject.c.track-bg`/`track-fill` pointaient sur `surface.inverse` et
      `surface.celebrate` — deux **surfaces** employées comme piste —, d'où un
      anneau plein indigo sur une matière « Pas encore commencé » en clair, et
      une piste **invisible** (1,02:1 sur la carte) en sombre. Les deux
      plateformes partagent le jeton : le web est corrigé par la même ligne.
      Captures de parité refaites, les huit planches. (2) **`scripts/recette-ios.sh`**
      (ADR 0066, chemin A) : compte éphémère créé, consenti, code posé,
      application lancée **déjà connectée**, compte effacé par `trap` même sur
      Ctrl-C ; jeton Management lu dans le **trousseau**, mot de passe et code
      jamais affichés. (3) **`RecetteAutoSignIn`**, en `#if DEBUG` seulement,
      plus la barrière `scripts/check-ios-recette-debug.mjs` dans `pnpm guards`,
      vue échouer puis passer. **Audit du même jour : dix corrections.** La
      barrière se laissait ouvrir de deux façons reproduites sur l'arbre réel
      (`#else // Release` non reconnu, `#if DEBUG` écrit dans une chaîne lu
      comme une vraie directive) ; elle porte maintenant ses propres épreuves,
      rejouées à chaque exécution. Le clou de l'hôte ne gardait rien, faute de
      référence ATTENDUE : `OVERLEARN_RECETTE_PROJECT_REF` est désormais
      versionnée, et le script comme l'application REFUSENT devant un autre
      projet. Le jeton Management n'est plus nécessaire : la CLI Supabase
      détient déjà celui d'Ibrahima. **NON JOUÉ** : la seconde recette I2
      elle-même, que la session d'audit joue.

- [x] 2026-11-07 — **Phase 3 fusionnée dans `main`** : PR #5 (3a), #6 (3b) et
      #7 (3c), CI verte sur `main` après chacune
- [x] 2026-11-07 — **Phase 3d fusionnée dans `main`** (PR #8), CI verte sur
      `main` : double facteur de l'équipe, import/export en masse, images,
      aperçu téléphone
- [x] 2026-11-07 — **Phase 4 fusionnée dans `main`** (PR #9), CI verte sur
      `main`, branche supprimée : outils de simulation, les sept scénarios en
      Playwright, les quatre corrections de l'audit, `docs/test-familles.md`,
      et le durcissement demandé à l'audit — une famille réelle ne peut plus
      devenir un compte de test (domaine d'adresse réservé, compte neuf et
      vide, trigger sur `parents`, interrupteur `simulation_enabled` faux par
      défaut donc en production ; ADR 0033 révisé)
- [x] 2026-11-07 — **`main` porte les phases 0 à 4.** Les prochaines étapes ne
      sont plus du code : appliquer les migrations sur Paris, puis la session
      de test avec cinq familles
- [ ] **Organiser la session de test avec cinq familles** :
      `docs/test-familles.md` dit comment (local ou préversion, ce qu'il faut
      observer, le questionnaire). Rien n'est déployé : le choix de
      l'environnement est à trancher
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [x] 2026-11-08 — **Migrations appliquées sur Paris** : les 76 migrations des
      phases 0 à 4 et de design v1 sont en place (`supabase db push --linked`,
      lancé par Ibrahima), et `main` est déployé. Le blocage venait du plan
      Hobby de Vercel, qui refuse un déploiement dont l'auteur du commit n'est
      pas contributeur sur un dépôt privé : les fusions se font donc en local.
- [x] 2026-11-08 — **Plan design v2 reçu et recopié** dans
      `docs/plan-design-v2.md` (verbatim). Sept phases, une PR par phase ; A et
      F, et toute PR portant une migration, s'arrêtent pour l'audit
- [x] 2026-11-08 — **Phase A — chaîne de mise en ligne** (branche
      `docs/premier-admin`) : `deploy.yml` enchaîne CI → `supabase db push` →
      `vercel deploy --prod` sur chaque fusion dans `main`, le déploiement
      automatique de Vercel est coupé par `apps/web/vercel.json`, `ci.yml`
      devient appelable (`workflow_call`) et saute le job `e2e` sur un
      changement de documentation seule. `docs/environnements.md` liste les
      variables, les six secrets et les réglages du tableau de bord ; ADR 0040
- [x] 2026-11-08 — **Invitation d'un membre d'équipe depuis `/admin/equipe`** :
      courriel d'invitation (modèle français, `supabase/templates/invite.html`),
      mot de passe choisi par la personne, puis `/admin/securite` pour le second
      facteur. Un compte déjà inscrit reçoit seulement son rôle. Parcours
      vérifié de bout en bout (Mailpit → lien → mot de passe → second facteur)
- [x] 2026-11-08 — **Migrations de Paris : rien à appliquer.** Les 76 migrations
      locales sont toutes présentes sur le projet distant
      (`supabase migration list`), et le site en ligne sert bien la design v1
- [x] 2026-11-08 — **Six secrets GitHub posés** (Ibrahima) et **la chaîne de
      mise en ligne tourne de bout en bout** : run « Recette » entièrement vert
      (CI → `migrate` → `deploy`), les deux migrations de la PR 12 appliquées
      sur Paris, `Remote database is up to date.` au run suivant. 78 migrations
      locales, 78 à distance.
      Deux corrections ont été nécessaires sur `deploy.yml`, et elles valent
      d'être retenues : le CLI 3.0 vise la base **locale** par défaut même après
      `supabase link` (d'où `--remote`, l'orthographe non dépréciée de
      `--linked`), et `db push` refuse d'écrire sans confirmation quand la
      sortie n'est pas un terminal (d'où `--yes`, la relecture ayant eu lieu en
      amont sur la PR). Les deux workflows sont passés en `contents: read`
- [ ] **Vérifier `OVERLEARN_COOKIE_SECRET` sur Vercel** : seule variable
      obligatoire qui ne vient de nulle part (elle se génère). Son absence ne
      casse pas l'accueil mais le premier écran qui signe un cookie
      (`/qui-joue`, verrou parental). Le CLI Vercel de cette machine est
      connecté à `ibou1003`, pas au compte propriétaire du projet : la
      vérification se fait depuis le tableau de bord
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [ ] **Régler le modèle de courriel d'invitation sur le projet distant**
      (Authentication → Email Templates → Invite user) : le lien doit porter
      `token_hash`, pas `{{ .ConfirmationURL }}` — sinon la session arrive dans
      le fragment de l'URL, que le serveur ne voit pas, et l'invitation tombe
      sur « ce lien n'est plus valable »
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [ ] **Créer le compte Brevo** (Ibrahima) puis brancher le SMTP dédié :
      sans lui, le serveur intégré de Supabase plafonne à quelques courriels par
      heure, donc trois invitations d'affilée suffisent à bloquer la quatrième
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [x] 2026-11-08 — **Contenu de démonstration chargé sur Paris** (Ibrahima) :
      4 exercices, 2 textes, 1 leçon, tous `is_demo` — donc supprimables d'un
      clic depuis `/admin/simulation`
- [ ] **Les trois vérifications d'après-déploiement sur Paris** : activer TOTP
      dans les réglages d'authentification du projet distant (sinon personne ne
      peut inscrire de second facteur, et l'administration est fermée à tous),
      vérifier que le seau `media` est bien privé, et **laisser
      `simulation_enabled` à faux** — c'est sa valeur de migration, donc rien à
      faire, mais c'est à vérifier après coup : ouvert, il donnerait accès au
      travail des enfants des comptes de test et à leur horloge
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [x] 2026-11-08 — **Premier administrateur nommé sur Paris** (Ibrahima) :
      connexion à `https://over-learn.vercel.app/admin` avec second facteur, et
      le contenu s'affiche. **Phase A terminée.** Reste à inviter Aïda en
      `editor` depuis `/admin/equipe`, ce qui demande d'abord le modèle de
      courriel `token_hash` sur le projet distant (voir plus haut)
- [ ] **Publier du contenu réel** : la base de recette ne porte pour l'instant
      que le contenu de démonstration (4 exercices, 2 textes, 1 leçon). Le vrai
      contenu est le travail d'Aïda, depuis `/admin`
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [ ] **Classer les codes de récupération Vercel** dans un gestionnaire de mots
      de passe, puis supprimer
      `~/ClaudeScratch/over-learn/2026-11-08/vercel-recovery-codes-*.txt`
      (sorti de la racine du dépôt le 2026-11-08, jamais suivi par git)
      — au 2026-12-10, il reste : le fichier
      `vercel-recovery-codes-overlearn00@gmail.com.txt` est toujours dans
      `~/ClaudeScratch/over-learn/2026-11-08/`, à côté d'un
      `acces-admin-local.txt`.
- [x] 2026-11-08 — ~~**Design v0 — choisir un des trois thèmes**~~ —
      **abandonné** : Aïda a livré la charte graphique v2 et les maquettes. Les
      trois directions provisoires, la page `/dev/themes`, le cookie de thème
      et le drapeau `OVERLEARN_DEV_THEMES` sont supprimés (ADR 0038). Les
      captures `docs/screens/design-v0/` restent comme trace du travail.
- [x] 2026-11-08 — **Design v1 fusionnée dans `main`** (PR #11), CI verte sur
      `main` : la charte v2 est appliquée, les quatre écrans maquettés sont
      construits, l'onglet « Cours », les leçons, la pagination et l'avancement
      de lecture existent. Les comparaisons maquette/écran sont dans
      `docs/screens/design-v1/comparaison-*.png`

- [x] 2026-11-10 — **La fusion d'une PR se fait en local, jamais par GitHub.**
      Le commit de fusion de la PR 13, créé par `gh pr merge`, portait l'auteur
      `ibou1003` ; le plan Hobby de Vercel refuse un déploiement dont l'auteur
      n'est pas membre du dépôt privé, et un dépôt privé sur ce plan n'accepte
      aucun collaborateur. Le job `deploy` a attendu **six heures** sans un mot
      d'erreur. Deux réponses : la règle de fusion (`git merge --no-ff` puis
      `git push`, documentée dans `docs/environnements.md`), et un workflow qui
      ne peut plus attendre indéfiniment — `--no-wait` puis interrogation de
      l'API Vercel, échec au bout de dix minutes ou dès l'état `ERROR`
- [x] 2026-11-10 — **Phase B en ligne** (PR 13, fusionnée, run Recette vert) :
      la barre du haut, les trois coquilles et les fondations de mise en page
      sont servies par `https://over-learn.vercel.app`
      (détail : quatre points de rupture en tokens, conteneur de 1 200 px,
      grille de 12 colonnes, échelle de titres en `clamp()`, texte borné à
      65 caractères, tokens d'ombre, icônes `lucide-react` par un registre
      fermé ; ADR 0041. **Non livré** : les intitulés des cinq groupes de la
      colonne d'administration, qui demandent cinq clés `ui_strings`, donc une
      migration — réservée à l'audit, et reportée à la phase F)
- [x] 2026-11-10 — **Phase C en ligne** (PR 14, auditée et fusionnée en local,
      run Recette vert) : accueil refait (bandeau
      en deux colonnes avec l'écran de l'élève dans un cadre de téléphone,
      trois étapes, question de reformulation jouable, section parents, cinq
      publics d'établissements, tarif lu dans les réglages, six questions
      fréquentes, pied de page indigo), page `/etablissements`, mode
      démonstration `/demo` sans compte ni écriture, écrans de connexion en
      deux colonnes avec panneau de marque, et fermeture des inscriptions
      pilotée par le réglage `public_signup_open`. ADR 0042.
      **Non livré** : l'adresse de contact de la page établissements (aucune
      n'existe — en inventer une publierait une adresse morte), et la FAQ en
      table ordonnée, qui appartient à la phase F
- [x] 2026-11-10 — **Phase D — application de l'élève** (branche
      `feat/design-v2-app-enfant`, PR 15, aucune migration donc fusionnée sans
      audit — **fusion en local** dans `main`, commit de fusion signé
      `overlearn00`) : accueil en
      deux colonnes avec colonne latérale (avatar, série, badges), menu de
      profil derrière l'avatar et le prénom, exercice en mode focus (barre
      d'avancement, cartes de réponse de 56 px et plus numérotées 1-4 avec le
      clavier, corail sur « Valider », panneau de retour coloré avec avatar et
      explication), lecture élargie à la mesure de lecture sur grand écran.
      **Non livré** : bibliothèque, progrès, badges, éditeur d'avatar et
      réglages gardent la colonne téléphone — ils fonctionnent, ils n'ont pas
      été repris
- [x] 2026-11-10 — **Revue de la phase D — PR A, les treize corrections
      d'interface** (branche `fix/revue-phase-d-ui`, PR 17, migrations
      approuvées à l'audit, **fusionnée en local** dans `main`, commit de
      fusion signé `overlearn00`) : brief recopié verbatim dans `docs/brief-phase-d-revue.md`.
      Comptes du tableau de bord (un `select('*')` sur une table dont une
      colonne n'est pas lisible : Postgres refusait la requête entière et le
      `?? 0` transformait le refus en zéro), « Relire le texte » sur une
      question de compréhension servie par l'exercice du jour, la bonne réponse
      dite dans le panneau de retour, écran de fin de série devenu un moment de
      récompense, accueil (badges gagnés d'abord, une seule salutation,
      exercice du jour en premier sur téléphone, état « fait aujourd'hui »),
      lecture (la page défile sur téléphone, « Écouter » au contour, le texte
      devient UN arrêt de tabulation avec les flèches), typographie française
      posée à l'affichage par un seul helper (`packages/i18n/typography.ts`,
      sept tests unitaires), progression, galerie de badges, éditeur d'avatar en
      pastilles visuelles, filtres des cours nommés, numéros d'aide en `tel:`,
      déclencheur du menu de profil en vrai bouton.
      **Trois migrations malgré le brief** (qui demandait « UI only ») : les
      nouvelles clés `ui_strings`, la fonction `settled_exercise_answer` (la
      bonne réponse n'est pas lisible par un client) et `done_today` sur
      `daily_exercise` (« aujourd'hui » est le jour de la famille sur l'heure
      applicative). La PR n'a donc **pas** été fusionnée d'office : la règle du
      plan design v2 veut qu'une PR portant une migration s'arrête pour l'audit.
      L'audit a demandé et obtenu 12 assertions pgTAP de plus
      (`B2_settled_answer_and_done_today.sql`), et les briefs recopiés sortent
      du périmètre de Prettier, qui fusionnait leurs listes numérotées
- [x] 2026-11-10 — **Revue de la phase D — PR B, verrou parental et
      chiffres** (branche `fix/admin-behind-parent-lock`, PR 18, approuvée à
      l'audit, **fusionnée en local** dans `main`, commit de fusion signé
      `overlearn00`, run Recette vert : CI, migration `child_metrics` appliquée
      sur Paris, déploiement) : `/admin` et `/espace-parent/*`
      derrière le code parental (proxy, `requireStaff`, et un
      `app/admin/layout.tsx` pour que la vingt-et-unième page d'administration
      ne puisse pas l'oublier), et `child_metrics` — une seule définition des
      chiffres, en SQL, comptés par QUESTION et non par essai ; l'écran de fin,
      la progression de l'élève et celle du parent la lisent, `child_progress`
      lui délègue. 14 assertions pgTAP rejouent le cas du rapport.
      **Trouvé en écrivant le test** : « Qui joue ? » listait TOUS les enfants
      de la base pour un compte à la fois famille et membre d'équipe — donc
      celui d'Ibrahima et celui d'Aïda. `children` porte une politique de
      lecture pour l'équipe (nécessaire à `/admin/familles`) et
      `listChildren()` s'en remettait à la RLS seule ; un clic installait le
      mode enfant sur le profil d'un inconnu. Le filtre sur `parent_id` est
      maintenant écrit dans la requête.
      **Audit (brief `docs/brief-phase-d-audit.md`)** : la même fuite fermée à
      deux autres portes (choix d'un profil, progression par son adresse) ;
      `/admin` gardé par un marqueur signé « mode enfant engagé »
      (`ol_child_lock`) au lieu de la fenêtre de trente minutes, qui renvoyait
      un éditeur au code toutes les demi-heures ; « du premier coup » et « sans
      aide » comptés sur la PREMIÈRE série où la question a été posée
- [x] 2026-11-10 — **Latence de validation d'une réponse : mesurée de nouveau**
      après le passage en `cdg1`. Les pages dynamiques de production qui lisent
      la base répondent en **0,19 à 0,28 s** (TTFB, trois appels chacune sur
      `/`, `/connexion`, `/etablissements`), et **1,7 s** sur un démarrage à
      froid de la fonction. Les 3 à 5 s observées à la revue venaient donc bien
      de la distance entre Vercel et Supabase, et elles ont disparu.
      **Non mesuré** : le parcours complet « Valider ma réponse » bout en bout,
      qui demande une session de famille connectée sur la production — à faire
      depuis le navigateur d'Ibrahima, en comptant simplement le temps entre le
      clic et le panneau de retour
- [x] 2026-11-10 — **Finitions de la phase D** (branche
      `fix/phase-d-finitions`, PR 19, arrêtée pour l'audit — deux migrations —
      puis **fusionnée en local** dans `main`, commit de fusion signé
      `overlearn00`). Brief recopié dans
      `docs/brief-phase-d-finitions.md`. Pluriels dans `t()` (forme ICU
      `{count, plural, one {…} other {…}}`, règle de la langue par
      `Intl.PluralRules`, sept tests unitaires) et 38 textes passés à cette
      forme — sans écraser un texte déjà corrigé par Aïda ; éditeur d'avatar en
      grille à largeur minimale, verrou en icône et ligne courte ; la bulle de
      fin de série ne répète plus le titre ; « Faire une autre série » sur
      l'accueil ; le message de l'avatar choisi en base
      (`avatar_message_today`), seulement le jour de la famille où il a été
      posé. Les clés `.one` ne sont plus lues : à supprimer depuis
      l'administration si Aïda le souhaite
- [x] 2026-11-10 — **Phase E — espace parent** (branche
      `feat/design-v2-espace-parent`, PR 20, arrêtée pour l'audit — une
      migration de textes — puis **fusionnée en local** dans `main`, commit de
      fusion signé `overlearn00`). Brief recopié
      dans `docs/brief-phase-e-et-formules.md`. Une carte par enfant (dernière
      série, série en cours, un anneau par matière lu dans `child_metrics`,
      derniers badges), écran du code parental qui dit où l'on va et pourquoi
      le code est demandé, réglages en sections avec zone sensible, état de
      l'abonnement en pastille, états vides illustrés (SVG originaux). Deux
      courses dans les e2e corrigées au passage
- [x] 2026-11-10 — **Formules d'abonnement éditables fusionnées dans `main`**
      (branche `feat/plans-editables`, PR 21, auditée ; CI verte sur la PR —
      `changes`, `quality`, `database`, `e2e` — fusion en local, commit
      `b02376a`, Recette verte : migrations sur Paris puis déploiement). Table
      `plans`, écran `/admin/formules`, prix Stripe synchronisé côté serveur
      (nouveau prix + ancien archivé), site public et abonnement qui lisent
      `plans`, réglages de prix supprimés. **À décider par Ibrahima** : le
      montant mensuel repris du site (9,90 €, jamais confirmé) et le montant
      annuel (absent, la formule attend). La synchronisation Stripe n'est pas
      testée contre Stripe : aucune clé de test n'est branchée.
      **Audit (brief `docs/brief-formules-audit.md`)** : le paiement est refusé
      si le prix Stripe ne dit pas le même montant, la même devise et la même
      période que la formule ; l'administration affiche « non synchronisée » et
      propose « Resynchroniser » ; la clé du prix Stripe est gelée dès qu'un
      prix existe (OL060) ; une formule ne se supprime plus, elle se retire de
      la vente. **Dernière correction, après approbation de l'audit** : un prix
      Stripe facturé « tous les N mois » (`interval_count` différent de 1) ne
      correspond plus à une formule mensuelle — même montant, même unité, mais
      prélevé trois fois moins souvent ; le paiement est refusé et
      l'administration dit « non synchronisée » (test unitaire dans
      `apps/web/e2e/00-prix-formule.spec.ts`)
- [x] 2026-11-11 — **Phase F en ligne** (branche `feat/design-v2-admin`, PR 22,
      auditée puis **fusionnée en local** dans `main`, commit de fusion signé
      `overlearn00` ; run Recette vert : CI, sept migrations appliquées sur
      Paris, déploiement). Brief recopié dans `docs/brief-phase-f.md`, décisions
      dans l'ADR 0043.
      Tableau de bord refait (quatre tuiles, **grille de couverture matière ×
      niveau** calculée en base par `content_coverage()`, actions rapides,
      dernières actions du journal pour les administrateurs) ; les listes de
      gestion sont de vraies **tables** (en-têtes `th scope`, légende qui compte
      les lignes, pastilles d'état, filtres en barre d'outils, actions de ligne,
      états vides) — exercices, textes, leçons, images, matières, thèmes,
      badges, avatar, textes d'interface, équipe, journal ; les écrans qui
      éditaient **en ligne** (thèmes, matières, badges, images) ouvrent
      maintenant **un seul formulaire** (`?modifier=…`), ce qui corrige un vrai
      défaut d'accessibilité : quatre formulaires portaient quatre fois les
      mêmes identifiants de champs, donc chaque étiquette désignait le premier
      et le clavier n'atteignait jamais les autres.
      **Les cinq groupes de la colonne d'administration ont leur intitulé**
      (plus un sixième, « Site public ») — le point laissé par la phase B — et
      « Textes » / « Textes de l'interface » ne se confondent plus.
      **La FAQ est une table ordonnée** (`faq_items`, point laissé par la phase
      C) : écran `/admin/faq`, ordre échangé en SQL par `move_faq_item`,
      statut à quatre états, français obligatoire ; les six questions ont été
      déplacées mot pour mot depuis `ui_strings` et les douze clés supprimées.
      **La syntaxe ICU est vérifiée à l'écriture** (demande de l'audit de la PR 19) : `icu_message_error()` et un trigger sur `ui_strings` refusent les
      accolades déséquilibrées (OL061), un pluriel sans branche `other` (OL062)
      et un trou que le produit ne sait pas remplir (OL063) ; la migration passe
      tout le corpus au crible avant d'installer la règle.
      **Nouvel écran `/admin/site`** : les textes du site public rassemblés par
      page, le visuel du bandeau choisi dans la médiathèque (réglage
      `site_hero_media_id`, vide par défaut : le repli est l'écran réel de
      l'élève), et les renvois vers la FAQ et les formules. 33 assertions pgTAP
      (`B5_icu_faq_and_coverage.sql`), guide d'Aïda complété (sections 7 et 8).
      **Trois défauts trouvés en chemin, corrigés ici** : (1) un texte
      d'interface ne pouvait pas être supprimé, **en silence** —
      `ui_strings_role_guard` rendait `new` sur un DELETE, donc NULL, et un
      trigger BEFORE qui rend NULL annule la ligne (`delete` répondait
      « DELETE 0 » sans rien dire) ; (2) `pnpm i18n:pull` **tronquait le repli
      français à mille textes** — PostgREST borne toute réponse à mille lignes
      sans erreur, et le corpus les a dépassées : l'export perdait les
      soixante-quatorze clés de l'espace professeur, donc elles se seraient
      affichées en clé brute au premier chargement ; (3) cinq libellés
      manquaient (les trois actions de journal des formules de la PR 21, et les
      groupes de réglages `lecture` et `site`), affichés en clé brute.
      **Non livré** : l'adresse de contact de la page établissements (toujours
      inexistante) ; la FAQ n'a pas de garde de transition de statut en base
      (comme les exercices) — le contrôle des transitions reste côté écran,
      les contraintes de la table suffisant à interdire une question vide
      ; les captures d'écran et Lighthouse, qui sont la phase G.
      **Ajout demandé par l'audit, livré avant la fusion** : le NOM d'un trou
      doit exister dans sa référence — le français de la même clé pour une autre
      langue, la valeur précédente pour une modification du français. `{prenon}`
      est bien formé et passait la garde de syntaxe ; il s'affichait tel quel à
      l'enfant. Une clé française neuve n'a pas de référence et passe, un nom en
      moins est permis, un nom inconnu est refusé (OL063, avec le nom dans le
      message), et le nom d'un pluriel compte comme un nom. La vérification du
      corpus a trouvé une divergence déjà livrée : l'aide anglaise
      `admin.strings.placeholders` montrait `{name}` là où le français montre
      `{prenom}`
- [x] 2026-11-11 — **Phase G en ligne** (branche `feat/design-v2-verification`,
      PR 23, CI verte, **fusionnée en local** dans `main`, commit de fusion
      signé `overlearn00` ; run Recette vert : CI, migrations, déploiement —
      les titres de document sont vérifiés sur le site en ligne). Captures de TOUS les écrans aux quatre points de rupture du
      plan (375, 768, 1280, 1440) dans `docs/screens/design-v2/` — 49 écrans,
      196 images, 29 Mo ; les 83 captures de `design-v1` sont supprimées (les
      quatre comparaisons maquette/écran restent, elles prouvent autre chose).
      Nouveau test de CI `e2e/17-largeur-320.spec.ts` : **aucune page ne défile
      de côté à 320 px**, écrans publics, famille et administration. Mesure
      Lighthouse de l'accessibilité (`pnpm lighthouse`, rapport dans
      `docs/screens/design-v2/accessibilite.md`). `docs/demo.md` : la
      démonstration de cinq minutes sur la recette, avec ce qu'il faut préparer
      la veille et quoi faire si un écran se comporte mal.
      **Trois défauts trouvés par ces vérifications, corrigés** :
      (1) `/etablissements` débordait sous 544 px — une piste de grille
      `minmax(32rem, 1fr)` ne descend jamais sous sa mesure, même dans un
      conteneur plus étroit ; les cinq grilles passent en
      `minmax(min(mesure, 100%), 1fr)` ;
      (2) **aucune page n'avait de `<title>`** : la racine posait un titre vide
      en annonçant que chaque écran poserait le sien, et aucun ne le faisait —
      un lecteur d'écran annonce ce titre à chaque navigation, et c'est souvent
      la seule chose qu'il annonce. `lib/metadata.ts` le lit dans `ui_strings`,
      la racine retombe sur le nom du produit, et sept écrans posent le leur ;
      (3) l'aperçu du bandeau d'accueil commençait par un `h3` juste après le
      `h1` de la page : un niveau de titre sauté, donc un plan de document faux.
      **Notes passées de 94-96 à 100/100** sur les quatre écrans du plan.
      **Non livré** : rien du périmètre de la phase G.
      **Le plan design v2 est terminé** : les sept phases A à G sont en ligne.
- [x] **Les lectures de familles par l'équipe** — option A, ADR 0097,
      demandé par Ibrahima le 2026-12-31 (audit complet)
      (`docs/decision-lectures-familles.md`, point 6 de l'audit de la PR 18,
      inscrit à la phase F par le brief). **Rien n'a été changé** : la décision
      touche la RLS de `parents`, `children` et `consents`, qui portent des
      données de mineurs. Aujourd'hui un membre d'équipe peut lire ces tables
      par l'API REST **sans laisser de trace**, alors que le chemin audité
      (`find_family`) journalise chaque consultation — le journal peut donc
      répondre faux à « qui a regardé ce dossier ». Deux options écrites avec
      leurs conséquences ; recommandation : retirer les trois politiques et
      passer par des fonctions journalisées, dans une PR à elle seule
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [x] **Tranché par Ibrahima le 2027-01-01 : un seul essai, celui de
      l'application (ADR 0098).** La question était : deux essais gratuits qui
      peuvent s'additionner. L'essai Stripe d'une formule (`plans.trial_days`, appliqué
      à l'abonnement payant) et l'essai gratuit du produit (réglage
      `subscription_trial_days`, compté par `access_state` avant tout paiement)
      sont deux mécanismes distincts : une famille peut avoir sept jours d'essai
      gratuit, s'abonner, puis recevoir encore l'essai Stripe de la formule. Il
      faut en garder un seul — ou décider explicitement qu'ils se cumulent — et
      que le site l'annonce de la même façon
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [x] 2026-11-10 — **`supabase/migrations/20261110170000_plans_and_pricing.sql`
      mis à la corbeille** (fichier non suivi laissé par une autre session,
      branche `feat/formules-et-tarifs` sans commit) : la PR 21 le remplace, il
      invente des prix (15 € et 20 €), et il crée la même table — les deux
      migrations ne pouvaient pas coexister
- [ ] **Créer le compte Stripe en mode test** (Ibrahima) : seul parcours qui
      n'est pas vérifié de bout en bout — voir « phase 2, finitions »
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [x] 2026-11-11 — **Recette manuelle de bout en bout sur la Recette en ligne**
      (`docs/recette-manuelle-2026-11-11.md`, brief recopié dans
      `docs/brief-recette-manuelle.md`). 65 vérifications, 25 constats :
      1 bloquant, 13 gênants, 11 cosmétiques. Treize enregistrements `[QA]` :
      dix archivés, la famille de test supprimée, deux restés faute de moyen de
      les retirer depuis l'administration. `simulation_enabled`, ouvert pour la
      section C sur accord d'Ibrahima, a été remis à faux
- [x] **Corriger le bloquant : un exercice refusé par la base arrête la série
      d'un enfant.** Quand la validation d'une réponse échoue (`OL012`), l'écran
      dit « Cet exercice n'est pas disponible. » et ne propose que « Terminer »,
      qui abandonne toute la série. Il faut passer la question et continuer.
      Chemin atteignable par une vraie famille dès qu'un exercice est dépublié
      ou archivé pendant qu'un enfant y répond
      — vérifié le 2026-12-10 : la règle est passée en base —
      `supabase/migrations/20261129110000_skip_unpublished_and_level_from_child.sql:137`
      (`p_skip_if_unpublished`), appelée par
      `apps/web/app/enfant/serie/[id]/actions.ts:51`.
- [x] **Corriger la fuite de brouillons en mode enfant pour l'équipe.**
      `listExercises` (`apps/web/lib/content.ts`) ne filtre pas sur `status` et
      s'en remet à la RLS ; or `exercises_write_staff` est déclarée `for all`,
      donc un `admin` ou un `editor` lit tous les exercices, y compris depuis
      les écrans de l'enfant. Les écrans clients doivent filtrer eux-mêmes
      — vérifié le 2026-12-10 : `listExercises` filtre lui-même, en
      `apps/web/lib/content.ts:253` ; les trois autres lectures clientes le font
      aussi, l. 108, 142 et 285.
- [x] **Une seule source pour la limite d'enfants.** Le site et la page
      d'abonnement disent « Jusqu'à 2 enfants par compte » ; un troisième profil
      se crée sans résistance, parce que `app_settings.max_children_per_account`
      vaut 6. Le réglage passe à 2, tenu en SQL à la création, et c'est lui que
      lisent le site et la page d'abonnement
      — vérifié le 2026-12-10 :
      `supabase/migrations/20261111140300_one_child_limit.sql` pose le réglage à 2
      (l. 29), passe le repli du garde-fou de 6 à 2 (l. 52), efface le doublon
      `subscription_tier_child_count` (l. 38) et aligne `account_state` et
      `access_state` sur la clé `max_children` ; l'accueil le lit en
      `apps/web/app/page.tsx:325`.
- [ ] **Rendre l'onboarding d'une famille neuve rejouable.** Un compte créé
      depuis `/admin/simulation` naît avec son consentement et son code déjà
      posés, et les inscriptions publiques sont fermées : le consentement
      horodaté, la version des CGU acceptée et la création du code parental ne
      sont vérifiables par aucun chemin sur la Recette
- [ ] **Compléter le corpus anglais.** Plusieurs chaînes retombent sur le
      français : conforme à la règle de repli, mais à finir avant d'annoncer
      l'anglais. Reporté explicitement par Ibrahima le 2026-11-11
      — au 2026-12-10, il reste : six clés sur 1 111 n'ont pas d'anglais dans les
      migrations — `billing.ios.readOnly`, `licences.title`, `licences.intro`,
      `licences.menu`, `staff.onWeb.title`, `staff.onWeb.body` : exactement les
      six que nomme « I2 — ce qui attend Ibrahima ».
- [x] 2026-11-11 — **Corrections de la recette, PR 25 (`fix/recette-ui`)** :
      les onze numéros qui ne demandaient aucune migration. Le plus important
      est le n° 2 — la porte de publication est désormais écrite
      explicitement dans `lib/content.ts` et `lib/resources.ts`, parce que la
      politique d'écriture de l'équipe couvre aussi le SELECT : un compte
      d'équipe en mode enfant lisait les brouillons. Avec : les formulaires de
      contenu gardent ce qui a été tapé après un refus (`useActionState`), le
      bouton « Publier » est inerte avec son motif, l'abandon d'une série mène
      à l'écran de fin, l'export des leçons rend des leçons, et la connexion
      garde l'adresse après un mot de passe faux
- [x] 2026-11-11 — **Corrections de la recette, PR 26 (`fix/recette-db`)**
      fusionnée après audit, CI verte, Recette redéployée. Les cinq points de
      l'audit sont corrigés en plus des treize numéros : formules réservées à
      l'administration, type d'exercice figé par un déclencheur (donc aussi à
      l'import et à la restauration), « jamais publié » lu dans la transition
      quittée et dans les photos de révision, saut qui ne consomme plus
      d'essai, et aperçu d'import qui annonce ce qui partira en ligne. Trois
      défauts trouvés en chemin : la cascade `exercises.text_id`, deux zones
      `aria-live` par écran, et `attempt_session_state` qui comptait les sauts
- [x] 2026-11-11 — **Les deux traces `[QA]` sont supprimées** par la nouvelle
      fonction, sur la Recette : l'exercice brouillon
      `4b10c91c-df96-494c-b886-d760e9b86634` et la formule
      `qa-recette-manuelle`. Tout le reste du contenu `[QA]` est **archivé** —
      3 exercices, 4 textes, 2 leçons, 1 question fréquente — et le reste,
      parce que la garde n'autorise la suppression que sur un brouillon jamais
      publié
- [ ] **Faire tourner les tests e2e dans l'image officielle Playwright.**
      Le 2026-11-11, quatre runs ont échoué d'affilée sans qu'une ligne de code
      soit en cause : les runners GitHub n'atteignaient plus les miroirs apt
      (« Temporary failure resolving security.ubuntu.com »), et
      `playwright install --with-deps` s'arrêtait avant le premier test.
      L'image `mcr.microsoft.com/playwright` porte déjà le navigateur et ses
      dépendances système : le job n'aurait plus rien à télécharger chez
      Ubuntu. Demandé par Ibrahima le 2026-11-11, **à ne pas démarrer** sans
      son accord
- [x] 2026-11-25 — **Couleur et thème : PR 28 fusionnée, Recette verte, en
      ligne.** Audit passé avant la fusion. Choix « Automatique / Clair /
      Sombre » rendu par le SERVEUR (cookie `ol_theme`, `data-theme` sur
      `<html>`, donc aucun clignotement), dans la barre du site, les réglages
      du parent et le confort de lecture de l'élève — où il s'appelle
      « Couleurs de l'écran », parce que « thème » désigne déjà la table
      `themes`. Celui de l'enfant vit dans ses `reading_preferences` (JSONB,
      aucune colonne ajoutée). Bandes de la page de vente qui n'ont plus jamais
      le même fond deux fois de suite ; carte de formule avec liseré et coches
      or, mentions secondaires à filet lilas ; icônes des bénéfices en lilas et
      or ; une couleur par matière sur les pastilles, les barres et les anneaux,
      attribuée par ordre d'affichage et non par une table figée dans le code.
      Aperçu du bandeau avec ses propres textes : une seule salutation, et plus
      le texte d'écran vide. Primitives inchangées : trois tokens semantic,
      vingt-cinq de composant, 100 paires AA. ADR 0044, captures 375 px
      avant/après dans `docs/screens/couleur-et-theme/`. Vérifié en ligne :
      `ol_theme=dark` rend `data-theme="dark"`, sans cookie aucun attribut
- [x] 2026-11-25 — **PR 29 : l'attente oubliée du parcours des formules.** La
      première Recette de la PR 28 est tombée sur `10b-formules` — un spec sur
      142, sans rapport avec les couleurs, et rien n'a été déployé (la chaîne
      `needs` a sauté `migrate` et `deploy`). Le test retirait une formule de la
      vente puis demandait l'accueil sans attendre la confirmation : sur un
      coureur lent, l'accueil arrivait avant la fin de l'écriture. Le code de la
      formule passe aussi dans le corps du test, sinon une répétition rejoue le
      même code et échoue pour une autre raison
- [x] 2026-11-29 — **PR 30 : l'accueil reconnaît un parent déjà connecté.** Le
      bandeau le savait — il n'y affiche qu'« Espace parent » — mais la barre et
      l'indice de démonstration l'ignoraient : on proposait « Connexion » à
      quelqu'un de connecté, sous la phrase « Sans compte, sans inscription ».
      La barre du site public affiche désormais « Espace parent » et
      « Se déconnecter », et l'indice ne s'adresse plus qu'au visiteur. L'état
      vient de la PAGE (propriété `signedIn`) et non d'un second
      `auth.getUser()` dans la coquille, qui est un aller-retour réseau de
      plus. Deux parcours e2e, un par état, qui visent l'intérieur de
      `.ol-site-header` : « Espace parent » est aussi le bouton du bandeau, le
      trouver sans portée ne prouverait rien. Aucune migration, aucune nouvelle
      clé `ui_strings`
- [ ] **Le bouton « Créer un compte » de la barre s'affiche encore à un parent
      connecté** (laissé hors périmètre de la PR 30) : deux boutons au contour
      côte à côte, dont un qui propose un compte à quelqu'un qui en a déjà un.
      À trancher — le masquer, ou le remplacer par autre chose
- [x] 2026-12-02 — **PR 39 : le job `deploy` sautait avec la CI.** Depuis la
      fusion de la PR 33, quatre exécutions de `Recette` (`52ff8e8`, `f5af6e3`,
      `e5ef1a9`, `68da00d`) ont montré `ci=skipped`, `migrate=success`,
      `deploy=SKIPPED` : la base de recette avait les lots 1 à 3, le web en
      ligne était resté la construction de la PR 38. Rien n'était rouge — un job
      sauté n'est pas un job en échec. Cause : la condition implicite d'un job
      qui a des `needs` est `success()`, et `success()` exige que TOUS les jobs
      en amont, de proche en proche, aient réussi ; le `ci` sauté deux rangs
      plus haut sautait donc `deploy`, que `migrate` ait réussi ou non.
      `deploy` porte désormais
      `if: ${{ !cancelled() && needs.migrate.result == 'success' }}`.
      `.github/forme-des-workflows.test.sh` gagne un sixième contrôle (tout job
      qui dépend transitivement d'un job portant un `if` doit porter un `if`) —
      vérifié dans les deux sens : il échoue sur l'ancien `deploy`, il passe sur
      le nouveau. Et les DEUX tests de forme tournent maintenant dans le job
      `quality` : ils ne vivaient qu'en local, lancés à la main, ce qui est
      exactement pourquoi le défaut a survécu à quatre fusions. ADR 0056,
      section « Correctif du 2026-12-02 ». Recette de la fusion : `ci=skipped`,
      `migrate=success`, **`deploy=success`**, Vercel `READY` sur le
      déploiement `--prod` de `ae75580`
- [x] 2026-12-02 — **PR 40 : un test de fumée après le déploiement** (ADR 0060).
      L'autre moitié du défaut de la PR 39 : rien n'était rouge, et les 143
      parcours Playwright ne pouvaient pas le voir, parce qu'ils jouent le web
      et la base DU MÊME commit sur une base jetable. Le décalage entre deux
      versions leur est invisible par construction. Nouveau job `fumee` dans
      `deploy.yml`, après `deploy`, qui joue sur le site réellement en ligne les
      deux gestes que les lots 1 à 3 ont déplacés en Postgres : supprimer un
      profil enfant (`delete_child`) et enregistrer une préférence de lecture
      (`set_reading_preferences`). Le second était le plus traître — l'écran
      enregistre sans bouton et sans attendre la réponse, donc un refus de la
      base ne dit RIEN à l'enfant : le réglage s'applique dans l'aperçu et se
      perd au rechargement. Quatre garde-fous : liste blanche d'adresses écrite
      dans `playwright.fumee.config.ts` (pas une variable), aucune clé secrète
      (le test ne voit que ce qu'un parent voit), il crée l'enfant `[QA]` qu'il
      supprime, et un secret manquant est une ERREUR et non un saut. Un échec ne
      défait rien : c'est une alarme, pas une barrière
- [x] 2026-12-03 — **Correctif demandé à l'audit de la PR 40** : le test
      commence par supprimer les restes `[QA] fumee` d'une exécution arrêtée en
      chemin, puis crée le sien. Le compte a une limite de deux profils : au
      deuxième reste, le bouton d'ajout disparaissait et plus aucune exécution
      ne pouvait repartir — l'alarme serait restée cassée pour une raison
      étrangère à ce qu'elle surveille. Le ménage passe par la MÊME fonction que
      le geste testé. Trouvé au passage : `enterChildMode` des helpers construit
      `new RegExp(name)`, et `[QA]` y est une classe de caractères — vérifié en
      node, `new RegExp(prenom).test(prenom)` rend `false`. Le test de fumée a
      donc sa propre entrée en mode enfant, qui cherche une chaîne
- [x] 2026-12-08 — **Les trois secrets du test de fumée n'existent plus**, et
      il n'y a plus rien à poser. Décision d'Ibrahima : on ne lui demande plus
      un mot de passe ni un code de test. La règle « aucun agent ne voit, ne
      tape ni ne stocke un identifiant » est désormais tenue en **supprimant
      l'objet à protéger** : le job crée le compte, s'en sert, puis l'efface, à
      chaque exécution (ADR 0065). Mot de passe `openssl rand -hex 24`, code de
      six chiffres tirés de `/dev/urandom`, les deux masqués ; clé secrète lue à
      la demande par l'API Management avec le jeton que `migrate` possède déjà,
      jamais écrite dans `GITHUB_ENV` ; nettoyage en `always()`, en cascade par
      `parents.id references auth.users (id) on delete cascade`.
      `scripts/fumee-setup.sh`, écrit une heure plus tôt pour qu'Ibrahima pose
      ces secrets lui-même, est supprimé : il demandait encore une frappe
- [x] **Le test de fumée n'a jamais tourné pour de vrai** : les trois
      garde-fous de la configuration sont vérifiés (adresse absente, adresse
      refusée, test découvert sur l'adresse autorisée), et `lint`, `typecheck`,
      `guards` et `format:check` passent. Mais le parcours lui-même n'a été joué
      ni en ligne (pas d'identifiants) ni en local (`supabase start` demande
      l'accord d'Ibrahima, et le disque est sous le seuil). Ses sélecteurs sont
      lus dans les écrans et repris des parcours existants, pas exécutés
      — vérifié le 2026-12-10 : `fumee` a tourné pour de vrai le 2026-12-09,
      exécution 48208298873 verte (PR #50) — c'est l'entrée cochée de
      `TACHES.md:437`, qui contredit celle-ci.
- [ ] **Recette manuelle de la PR 39, en ligne** : il reste à vérifier à la main
      les deux parcours cassés par le décalage (supprimer un enfant `[QA]` avec
      le code parental, et changer un réglage de lecture puis recharger). Il
      faut l'adresse, le mot de passe et le code parental de la famille de test
      jetable — `docs/brief-recette-manuelle.md` interdit de taper un mot de
      passe sans Ibrahima
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [x] **PR 37 (I1 — fondations iOS) repassée en brouillon le 2026-12-02** :
      aucun `xcodebuild test` joué, le dernier résultat consigné dans sa
      description est `** TEST FAILED **`. La PR 36 était déjà en brouillon
      — vérifié le 2026-12-10 : PR #37 fusionnée le 2026-12-03.
- [ ] **Trois couleurs à décider avec Aïda** (`/dev/couleurs`, fermée par
      défaut, `OVERLEARN_COLOUR_PREVIEW=enabled`) : l'or porte à la fois une
      matière et la réussite ; le mode sombre n'a qu'une seule surface teintée,
      donc la bande lilas y reste discrète — c'est précisément le retour des
      familles, et il n'est pas entièrement réparable sans elle ; un lilas plus
      foncé permettrait au lilas de devenir une couleur de texte (4,32:1
      aujourd'hui, 4,5 exigé)
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt

### Phase 5 — iOS (plan : `docs/plan-ios.md`, reçu et recopié le 2026-11-29)

- [x] 2026-11-29 — **Plan iOS reçu et recopié verbatim** dans
      `docs/plan-ios.md` (rédigé par Claude, et le fichier le dit en tête). Huit
      phases I0 à I8, puis Android A0 à A8 à ne pas démarrer. Périmètre iOS :
      **la partie famille seulement** — l'administration reste web
- [x] 2026-11-29 — **I0 — inventaire et décisions** (documentation et ADR
      seulement, aucun Swift, aucun SQL) :
      `docs/ios/parite.md` (35 fiches couvrant toute la partie famille, leurs
      RPC, leurs préfixes `ui_strings`, leurs cookies, et ce qui n'a pas
      d'équivalent SwiftUI) · `docs/ios/logique-a-deplacer.md` (les 31 actions
      serveur classées une par une, sept déplacements proposés, six PR
      candidates qui s'arrêtent pour audit) ·
      `docs/ios/etat-des-generateurs.md` (ce que `Tokens.swift` couvre
      vraiment : les 80 couleurs semantic dans les deux modes, et ce qui
      manque — les sept groupes non couleur et les 114 tokens de composant) ·
      **dix ADR, 0045 à 0054**
- [x] 2026-11-29 — **I1 — fondations** : `apps/ios` (projet Xcode généré par
      XcodeGen depuis `project.yml`) + paquet Swift `OverlearnKit` ·
      **générateur de tokens complété** : 80 couleurs semantic × 2 modes,
      **83 tokens semantic non couleur** et **114 tokens de composant** en
      Swift et en Kotlin, avec les conversions `rem` -> point, `clamp` -> borne
      basse + `Font.TextStyle`, `ch` -> point, flou CSS -> rayon SwiftUI ·
      **quatre polices embarquées** (les dix `.woff2` du web, licences OFL
      vérifiées et embarquées) · **i18n porté en Swift** : repli embarqué,
      cache, chargement depuis `ui_strings`, ICU (pluriels CLDR fr/en,
      variables, `=N`), typographie française, formats, ordre des replis et
      relevé des clés manquantes · **fichier de vecteurs partagé**
      (`packages/i18n/test-vectors/`), lu par la suite Playwright ET par la
      suite Swift · `xcconfig` versionné (URL et clé publiable, `DEVELOPMENT_TEAM`
      posé et vide) · connexion / déconnexion par `supabase-swift` ·
      thème Automatique / Clair / Sombre · `PrivacyInfo.xcprivacy` ·
      **70 tests Swift Testing** et **4 parcours XCUITest** joués en local ·
      **ADR 0060**. Pas de job CI iOS, et il n'y en aura pas (ADR 0054 révisé :
      le quota gratuit d'Actions compte une minute macOS pour dix)
      **Audit d'Ibrahima, trois correctifs ajoutés le 2026-12-02 :** (1) le
      manifeste déclare `NSPrivacyAccessedAPICategoryUserDefaults` avec la
      raison **CA92.1** — `OverlearnConfig` et `ThemeStore` l'emploient, et une
      API « à raison requise » non déclarée fait refuser la soumission ;
      `SystemBootTime` / **35F9.1** est noté pour I2. (2) le remplacement
      d'environnement est **fermé hors DEBUG** : un argument de lancement
      suffisait à pointer une application signée vers une autre base, où un
      parent aurait saisi son adresse et son mot de passe.
      `honouringOverrides`, dont le défaut est le drapeau de compilation, rend
      la garantie vérifiable depuis un run Debug. (3) la suite XCUITest, jamais
      jouée, échouait sur **3 tests sur 4** — et l'un des trois cachait un vrai
      défaut : `.accessibilityIdentifier` posé sur la carte de thème
      **descendait** sur les trois boutons et remplaçait le leur, donc
      `theme-dark` n'existait pour personne, **VoiceOver compris**. Les deux
      autres étaient la suite qui avait tort (des libellés de boutons cherchés
      dans `staticTexts`, et `43.99999999999994 < 44.0`).
      **Suite rejouée, machine libre** : `swift test` **70 tests, 11 suites,
      0 échec** ; `xcodebuild test` sur un iPhone 17 Pro effacé,
      **4 tests, 0 échec, `** TEST SUCCEEDED **`**
- [x] 2026-12-03 — **I2 — espace parent** (PR brouillon, **non fusionnée**) :
      mise en route (consentement + versions des textes, code parental, premier
      profil, dans l'ordre que `account_state()` impose) · enfants **liste,
      création, modification, suppression**, la limite venant de la base
      (`can_add_child`, OL002) et jamais recalculée en Swift · **« Qui joue ? »**
      et le mode enfant · **porte du code** (vérification, changement, oubli
      après connexion fraîche, messages `pin.gate.*`, OL001, OL004) · réglages
      (nom affiché, langue, thème, mot de passe) · **écran des licences** des
      quatre polices (condition de l'OFL) · **suppression du compte dans
      l'application** (règle App Store 5.1.1(v)), derrière la case, le mot à
      recopier et le code · **abonnement en lecture seule**, sans prix ni achat
      (I8) · drapeaux d'appareil au **Trousseau** (ADR 0050) avec référence de
      démarrage, donc un redémarrage ou une horloge reculée **referme** le
      verrou · manifeste de confidentialité complété
      (`SystemBootTime` / **35F9.1**, noté depuis I1) · **ADR 0061** (montage de
      test DEBUG) · `docs/ios/etats-d-appareil.md` (tableau exigé par l'ADR
      0050), `i2-cles-manquantes.md`, `i2-tableau-de-bord.md`,
      `i2-boite-de-confirmation.md` · **32 captures** clair et sombre dans
      `docs/screens/ios/i2/`, prises par la suite elle-même
      (`pnpm ios:captures`).
      **Suites jouées** (après les corrections du 2026-12-07) : `swift test`
      **148 tests, 18 suites, 0 échec** (70 avant I2) ; `xcodebuild test` sur
      iPhone 17 Pro **17 tests, 4 ignorés (captures), 0 échec,
      `** TEST SUCCEEDED **`** ; `pnpm verify` vert (contraste AA 100 paires,
      « rien en dur » 350 fichiers sans violation).
      **Aucun SQL, aucune migration, aucun changement de RLS ni d'auth.**
- [x] 2026-12-07 — **I2 — corrections d'audit** (`ca1ac5e` -> `510993e`, branche
      poussée, PR toujours en brouillon) : (1) le verrou parent ne dépend plus de
      l'horloge murale seule, et un **vrai redémarrage** est reconnu par
      `kern.boottime` et non par `now - uptime`, qui dérive à chaque veille ; le
      test « UN REDÉMARRAGE REFERME LA PORTE » passait à vide, il joue désormais
      le chemin exact (écriture à 600 s d'uptime, redémarrage, relecture à
      600 s). (2) la langue d'affichage **suit celle du compte** dès la réponse
      de `account_state()` : sans cela, un compte en anglais ne pouvait plus se
      supprimer (OL068 à chaque essai), ce que la règle App Store 5.1.1(v)
      n'autorise pas. (3) les deux boîtes destructrices passent en `.alert` :
      sur iOS 26 le `confirmationDialog` ne rendait **qu'un seul bouton**. (4)
      une clé de traduction manquante rend la **clé** en DEBUG et `""` en
      Release — trois écrans étaient partis muets. (5) l'`OSStatus` du Trousseau
      est lu : un `SecItemDelete` raté dans `enterChildMode()` laisse l'espace
      parent **ouvert**, c'est la seule panne qui ne doit pas passer inaperçue.
      32 captures refaites.
- [x] 2026-12-07 — **I2 — lots A, B et D** (`311378b` -> `0ed5055`, branche
      poussée, PR toujours en brouillon) :
      **A, les six clés semées** par une migration horodatée
      (`20261207200000_ui_strings_i2_parent_app.sql`), insertion simple sans
      `on conflict` — si une clé existe déjà, échouer est la bonne réponse,
      c'est qu'Aïda l'a écrite. Migration appliquée par Ibrahima, puis
      `pnpm i18n:pull` sur la **Recette cloud** : +6 clés, **−16** qui
      n'avaient jamais existé en Recette (`common.direction` et quinze
      `foundations.*`, entrées dans le repli embarqué depuis la phase 0 parce
      que la photo avait été prise sur une base locale). La règle est
      maintenant écrite en tête de `scripts/i18n-pull.mjs`.
      **D, la barrière des clés** (`scripts/check-ios-keys.mjs`, dans
      `pnpm guards`) : une clé citée par le code iOS qui manque au repli
      **fait échouer la construction**, jamais un avertissement. Elle lit le
      repli **embarqué** (celui que l'application lit vraiment) et échoue si
      les deux exemplaires diffèrent ; les clés fabriquées à l'exécution sont
      déclarées dans `apps/ios/cles-dynamiques.json`, dont les codes d'erreur
      sont lus dans `ownCodes` pour que la liste ne vieillisse pas ; les
      fichiers générés écartés sont **nommés** à chaque exécution.
      `docs/ios/i2-barriere-des-cles.md` garde la limite connue : une clé se
      cite en entier ou s'interpole, **jamais par `+`**.
      **B, la parité visuelle** : une carte par enfant dans l'espace parent
      (prénom, niveau, dernière série, série, compte de badges, un anneau par
      matière) et de grandes cartes dans « Qui joue ? ». Aucun nombre calculé
      en Swift. **Quatre appels par enfant + deux partagés = 14 requêtes pour
      trois enfants**, tenus par un test. Affichage progressif : la carte
      paraît avant ses chiffres, `nil` n'est jamais rendu par un zéro, une
      statistique perdue n'affiche aucun refus. Rond tokenisé à la place de
      l'avatar et **compte** à la place des badges (I5). Quatre icônes lucide
      en **PDF vectoriel** fabriquées hors ligne (`pnpm ios:icones`), vérifiées
      sans objet image et avec 17 à 114 tracés, licence ISC embarquée — l'écran
      des licences en montre cinq. Huit captures et huit planches
      (`pnpm ios:parite`, iPhone SE et 17 Pro Max, clair et sombre).
      Sorties réelles : **153 tests** `swift test`, **19 tests xcodebuild**
      (dont 11 de parcours) 0 échec, **`pnpm verify` vert**.
      Deux défauts trouvés en testant : `accessibilityIdentifier` sur un
      conteneur SwiftUI **descend sur tous ses descendants**, et sur un
      simulateur fraîchement créé le premier `tap()` n'amène pas toujours le
      clavier.
- [x] **I2 — les cinq constats graves de l'audit du 8 décembre** (2026-12-08) :
      (1) le bouton « mode enfant » **ne refermait pas le verrou** — l'enfant
      entrait dans l'espace parent sans code ; corrigé, deux tests, et la
      transition manquante ajoutée au tableau de `etats-d-appareil.md`.
      (3) la migration des six clés n'était pas rejouable : **nouveau fichier
      idempotent**, l'appliquée n'est pas retouchée, les deux remèdes et leur
      coût dans `docs/ios/i2-migration-idempotence.md`.
      (4) la barrière des clés se contournait de **six** façons : règle
      inversée (on part des sites d'appel), exclusion des fichiers générés
      **par chemin**, six contournements sur six refusés.
      (5) quatre tests passaient à vide : réparés, et le nouveau test de la
      borne murale **rougit** quand on supprime le garde qu'il couvre.
      (2) le comportement de `kern.boottime` quand on règle l'horloge
      **n'est pas mesuré** et rien n'a été corrigé : voir ci-dessous.
- [x] 2026-12-08 — **`kern.boottime` mesuré, et le constat 2 corrigé.**
      Ibrahima a reculé l'horloge du Mac de dix minutes et relevé les trois
      valeurs : le `boottime` a reculé de **647 s** (les 600 du réglage plus
      les 47 que `date` remet à zéro). Donc **il suit l'horloge murale** : ce
      n'est pas une mesure du démarrage, mais « l'heure actuelle moins le temps
      écoulé », recalculée à chaque réglage.
      **Ce que ça a changé** : la détection de redémarrage comparait deux
      horodatages muraux, tous deux sous la main de l'enfant. La parade est une
      **marque haute de l'horloge** (la plus grande heure murale jamais vue sur
      cet appareil, dans sa propre entrée de Trousseau, par appareil et non par
      compte), plus `mach_continuous_time()` comme second détecteur de
      redémarrage — il ne se règle pas. `ProcessInfo.systemUptime` n'est plus
      appelé : il ne comptait que le temps éveillé.
      **Rejoué sur le code du 7 décembre avec les gestes qu'un vrai téléphone
      permet, deux des quatre scénarios étaient réellement ouverts** (boottime
      ramené à sa valeur ; drapeau de 30 jours reculé de 5 jours après un
      redémarrage). Le troisième — recul d'une semaine puis sommeil — était
      déjà fermé : la première preuve le croyait rouge parce qu'elle déplaçait
      l'heure **sans** déplacer `kern.boottime`, un état qu'aucun téléphone ne
      produit. Détail dans `docs/ios/etats-d-appareil.md`.
      **Chaque garde est couvert** : supprimé un par un, chacun des sept fait
      rougir au moins un test. La borne « écart du compteur > durée de vie » a
      été retirée puis **remise** le même jour : elle couvre seule la
      chronologie « trois heures de sommeil, puis l'horloge replacée juste
      au-dessus de la marque », et l'avoir retirée parce qu'aucun test ne
      rougissait était le renversement exact de la leçon de la veille.
- [x] 2026-12-08 — **I2 — points 6, 7, 9 et 10 du rapport de relecture**
      (ordre imposé par la session de pilotage `local_412f0367`, qui a demandé
      7, puis 6, puis 9 et 10, puis 8 comme décision).
      **(7) le drapeau est relu au retour au premier plan.** `openParentArea()`
      le lisait une fois et `surface` restait à `.parentArea` jusqu'à la
      relance : un espace parent laissé à l'écran restait donc ouvert bien
      au-delà des trente minutes, et tout le travail sur la validité du drapeau
      ne servait à rien. `.onChange(of: scenePhase)` renvoie à la porte du
      code. **Le cas résiduel est écrit, pas découvert** : une application qui
      reste au premier plan SANS interruption plus de trente minutes garde sa
      fenêtre ; le fermer demande une minuterie, donc une autre décision.
      Un XCUITest le prouve (`-OLClockFactor 120`, `press(.home)`, 20 s,
      `activate()`, attente de `ecran-verrou`) — **et il a tourné le
      2026-12-08 à 03:43 : vert en 37,817 s**. Il était resté écrit mais JAMAIS
      EXÉCUTÉ pendant cinq heures, déclaré tel quel à chaque rapport ; ce n'est
      plus le cas.
      **(6)** deux coquilles `Refereme` -> `Referme`, et le commentaire de
      `StaffOnWebView` qui affirmait encore que `staff.onWeb.*` manquaient —
      sur la branche même qui les a semées.
      **(9) un UPDATE à zéro ligne ne passe plus pour un succès.** PostgREST
      rend **204 sans erreur** quand la RLS a caché la ligne : `updateChild` et
      `updateProfile` relisent donc la leur (`returning: .representation` +
      `.select("id").single()`), ce qui transforme ce silence en **PGRST116**.
      Conséquence vérifiée et non supposée : `ErrorKeys.database` ne traitait
      **pas** ce code, il retombait sur `error.generic` (« réessayez », devant
      un refus qui ne peut pas réussir). La correspondance est ajoutée avec son
      test, qui rougit sans elle. Le câblage `.select().single()` lui-même
      **n'est pas testé** : il n'y a aucun double HTTP dans la suite.
      **(10b) les compteurs de badges demandent le nombre au serveur.** Les
      deux lisaient toutes les lignes pour appeler `.count` dessus, sans aucune
      garde contre le plafond silencieux de **1000 lignes** de PostgREST — le
      mille-et-unième badge aurait disparu du total sans lever d'erreur.
      `select(..., head: true, count: .exact)` puis `PostgrestResponse.count` :
      c'est Postgres qui compte, sous la même RLS que la lecture. Si
      `Content-Range` manque, on lève au lieu de rendre 0, parce que 0 est une
      réponse crédible. `BadgeCode` et `EarnedBadge` sont supprimés.
      **(10a) NON corrigé, délibérément** : les 15 sites d'appel sont déjà
      `.disabled(store.isWorking)` et aucune clé `error.busy` n'existe dans
      `ui_strings` — la poser afficherait la clé brute à l'écran. Le
      raisonnement est écrit dans `run(_:)` plutôt qu'une clé inventée. Il faut
      qu'Aïda écrive le texte en base avant d'ajouter le message.
- [x] 2026-12-08 — **I2 — point 8 : `childLock` est dit, et la décision est
      reportée exprès.** La session de pilotage a tranché (b) dans I2, (a) en
      tâche à part. L'**addendum** de l'ADR 0050 écrit donc ce qui a été
      mesuré : le drapeau est lu à **un seul endroit de tout le code**
      (`ParentStore.pinGateReasonKey`, `ParentStore.swift:84`) pour choisir
      entre `pin.gate.why.childMode` et `pin.gate.why.time` — il **n'ouvre ni
      ne ferme aucune porte** —, et **son seul signal s'efface en reculant
      l'horloge**, parce qu'il tombe sous la marque haute comme les deux autres
      drapeaux. Dit aussi dans l'addendum, parce que c'est la tentation
      évidente : **ne PAS exempter `childLock` de la marque haute**. La règle
      « un doute sur l'heure ferme la porte » tient les deux autres drapeaux ;
      une exception ici rouvrirait la fenêtre de trente minutes qu'elle
      protège. C'est le prix d'un drapeau qui porte un indice et non un droit.
- [ ] **iOS — quand le mode enfant se restaure-t-il tout seul ? Décision de
      produit, hors I2.** Deux constats de la relecture de la PR 41 sont deux
      moitiés de la même question, et c'est pour ça qu'ils sont réunis ici :
      **(1)** `childLock` ne décide d'aucun accès — rien ne repasse en mode
      enfant une fois le code tapé, le parent qui sort de l'espace parent
      retombe sur « qui joue ? » (voir l'addendum de l'ADR 0050) ;
      **(2)** le drapeau de l'espace parent est relu au retour au premier plan,
      mais une application tenue au premier plan **sans interruption** plus de
      trente minutes garde sa fenêtre — verrouillage automatique désactivé,
      téléphone posé sur la table. Le cas est écrit dans
      `ParentFlowView.swift`, il n'est pas découvert.
      **Les options, à trancher avec Ibrahima :**
      (a) sortir de l'espace parent repasse en **mode enfant** tant que le
      marqueur est posé — ferme (1), ne touche pas (2) ;
      (b) une **minuterie** referme la fenêtre au bout des trente minutes même
      sans passage en arrière-plan — ferme (2), ne touche pas (1) ;
      (c) les deux, qui est la seule réponse complète et aussi la seule qui
      change deux comportements visibles d'un coup.
      **Pourquoi pas maintenant** : (a) et (b) changent ce que voit un parent,
      pas une ligne d'implémentation, et la PR 41 porte déjà cinq correctifs de
      sécurité. On ne glisse pas une décision de produit dans une PR de
      sécurité à une heure du matin.
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [ ] **iOS — 414 avertissements de concurrence noient la suite d'interface. Hygiène, pas échéance.**
      `xcodebuild test` sort **416 avertissements**, dont **414 de la même
      famille** : les méthodes XCUITest sont isolées au `MainActor`, les
      classes de test ne le sont pas. Les plus nombreux : 102 ×
      `call to main actor-isolated instance method 'tap()' in a synchronous nonisolated context`,
      52 × `exists`, 40 × `subscript(_:)`, 32 × `waitForExistence(timeout:)`,
      28 × `staticTexts`, 20 × `launchArguments`, 18 × `element(boundBy:)`,
      10 × `secureTextFields`.
      **Ce n'est PAS une migration en attente.** La cible compile déjà en mode
      langage Swift 6 avec vérification complète : `project.yml:41,44`
      (`SWIFT_VERSION: '6.0'`, `SWIFT_STRICT_CONCURRENCY: complete`),
      `Package.swift:52,57` (`.swiftLanguageMode(.v6)`), et
      `Config/Overlearn.xcconfig` ne surcharge ni l'un ni l'autre. Ces appels
      restent des avertissements du groupe `[#ActorIsolatedCall]` — **199
      occurrences du groupe, zéro erreur de concurrence** dans le journal.
      Deux choses seulement les promouvraient en erreurs :
      `SWIFT_TREAT_WARNINGS_AS_ERRORS`, posé explicitement à `false`
      (`project.yml:45`), ou une chaîne d'outils future qui durcirait le
      groupe.
      **Pourquoi le faire quand même** : 414 avertissements répétés à chaque
      build rendent invisible le 415ᵉ, celui qui compterait. Le remède est
      mécanique — `@MainActor` sur les classes de test — et il touche toute la
      suite, I1 comprise, donc il ne relève pas de I2. Bon moment : en même
      temps que le job CI iOS qui manque toujours (ADR 0054).
      _Relevé par la session d'audit I2 le 8 décembre 2026. La première
      version de cette note annonçait une échéance Swift 6 : c'était faux, la
      migration avait déjà eu lieu._
      **Recompté une seconde fois, sur un autre journal que celui de l'audit**
      (son journal : build de `c27fa7f` ; le mien : `xcodebuild test` du
      2026-12-08 01:16, même machine, même iPhone 17 Pro). **Les onze chiffres
      concordent** : 416 avertissements, 414 « main actor-isolated », 2 qui ne
      sont pas de la concurrence (`AppIntents.framework` absent), 199
      `[#ActorIsolatedCall]`, 0 erreur, et les huit familles dans le même
      ordre. Les quatre références de ligne ont été relues dans les fichiers,
      pas recopiées. Aucune divergence à arbitrer.
      **Ces comptes vieilliront** : le XCUITest ajouté pour le point 7
      (`testLaFenetreSeRefermeAuRetourAuPremierPlan`) écrit de nouveaux appels
      XCUITest, donc le prochain journal donnera un nombre plus grand. C'est la
      proportion qui compte, pas le nombre.
- [x] 2026-12-08 — **I2 — la recette réelle, et le compte qui manque. TRANCHÉ :
      ni le déclencheur, ni la ligne `parents`.** La cause était le **trousseau**
      (voir l'entrée « le trousseau refusé » plus bas). Les quatre relevés de la
      nuit restent ici parce qu'ils sont exacts et que personne d'autre ne les
      sait — mais l'hypothèse qu'ils posaient en (3 bis) est **fausse** : le
      compte neuf échouait lui aussi, et pour une raison qui n'était dans aucune
      des deux branches.
      Les quatre relevés, tels qu'ils ont été pris. Relevés par la session de pilotage (`local_412f0367`) sur l'appareil
      `C09D4DD3`, et inscrits ici tels qu'elle les a donnés.
      **(1) L'application a bien parlé à la Recette réelle.** Arguments de
      lancement relevés avec `lstart` : `Tue Dec 8 03:12:04 2026`, **aucun
      argument**, donc pas de `-OLFakeBackend`. C'est la **première preuve
      mesurée** de ce point, après trois rapports qui l'affirmaient sans
      l'établir.
      **(2) Une connexion a RÉUSSI à 03:13**, et elle a mené à
      `RouteFailureView` : `error.generic` surmontant un bouton « Continuer »
      **sans titre**. Le parcours parent est donc atteint, et c'est là qu'il
      échoue — pas à l'authentification.
      **(3) À 03:25, `ios.recette@example.com` a été REFUSÉ** par GoTrue
      (`invalid_credentials`) — **et on sait maintenant pourquoi : ce compte
      n'a JAMAIS existé.** Le tableau de bord de la Recette, ouvert avec
      Ibrahima vers 04:00, montre dix comptes et **aucune adresse ne commence
      par « ios »**. On a cherché une heure à se connecter à une adresse
      inventée.
      Le compte qui a réussi à 03:13 est le **compte personnel d'Ibrahima** —
      il existe bien en base. Son adresse n'est pas recopiée ici : c'est une
      donnée personnelle, et `TACHES.md` part sur GitHub. Ibrahima et la
      session de pilotage savent laquelle.
      → **La question « quel compte existe » est CLOSE.** Elle est remplacée
      par celle que la mesure a dégagée : **pourquoi un compte authentifié
      tombe-t-il sur l'écran d'échec ?** Le défaut est donc **après
      l'authentification**, et non dedans.
      **(3 bis) Le compte `ios.recette@test.overlearn.fr` a été CRÉÉ** sur la
      Recette dans la nuit du 2026-12-08, et sa connexion est en cours de test.
      Il tranchera entre les deux hypothèses : un compte neuf qui échoue aussi
      accuse le déclencheur `on_auth_user_created` ; un compte neuf qui passe
      accuse la ligne `parents` du compte d'Ibrahima, manquante ou abîmée.
      **(4) L'instrumentation n'a produit aucune ligne**, et c'était attendu :
      elle couvre `ParentGateway` et `ParentStore`, donc l'APRÈS-connexion, et
      la connexion de 03:25 a échoué avant de les atteindre. Elle reste donc
      **non prouvée à l'exécution** — elle compile, elle est installée
      (binaire du 2026-12-08 03:19:21), personne ne l'a vue écrire. La
      commande, le jour où l'écran échouera de nouveau :
      `log show --last 10m --predicate 'subsystem == "fr.overlearn.diagnostic"' --info`
- [x] 2026-12-08 — **LE TROUSSEAU REFUSÉ : la cause, mesurée, du défaut ouvert
      depuis le 2026-12-07** (`f2dc6bf`). `securityd` écrivait, à chaque
      lancement, une ligne et une seule :
      `Overlearn[24369] copy_matching Error Code=-34018 "Client has neither
application-identifier nor keychain-access-groups entitlements"`.
      La cible n'avait **aucun droit** (`adhoc, linker-signed`,
      `TeamIdentifier=not set`). Conséquence en chaîne : `supabase-swift` ne
      pouvait ni écrire ni relire la session ; `client.session` levait ;
      `accessToken()` rendait `nil` ; `ParentGateway.authorised()` refusait avec
      la clé générique — **juste après une connexion qui, elle, avait réussi**.
      Deux comptes, deux lancements, la même ligne (03:26:52 et 04:00:46).
      Correctif : `apps/ios/Overlearn/Overlearn.entitlements` +
      `CODE_SIGN_ENTITLEMENTS` dans `project.yml`, `.xcodeproj` régénéré. Après :
      **0** erreur `-34018`, **0** refus au journal.
      **À retenir au-delà du correctif** : les trois drapeaux d'appareil de
      l'ADR 0050 (`activeChild`, `parentUnlocked`, `childLock`) vivent dans le
      même trousseau. Ils étaient donc morts eux aussi. **Toute recette du
      verrou parental menée sur une build antérieure ne prouvait rien.**
      L'instrumentation du 2026-12-08 (point 4 de l'entrée précédente) a enfin
      écrit, et c'est elle qui a désigné le site du refus.
- [x] 2026-12-08 — **I2 point 1 — recette réelle contre la Recette, parcours
      complet** : `docs/recette-i2-ios-2026-12-08.md`, douze captures dans
      `docs/screens/recette-i2-ios/`. Compte `ios.recette@test.overlearn.fr`,
      mot de passe saisi par Ibrahima. Consentement, code parental, création et
      modification d'un enfant (CP → CM1 → CM2), « Qui joue ? », mode enfant,
      suppression d'enfant avec mauvais puis bon code : **tout passe**.
      **Le verrou parental de l'ADR 0050 est vérifié de bout en bout pour la
      première fois sur un vrai backend** : mode enfant → « Espace parent »
      redemande le code, avec la phrase exacte de l'ADR à l'écran.
      **Douze constats**, dont quatre graves, tous avec leur cause au fichier
      et à la ligne : le clavier numérique jeté sur les champs secrets, iOS qui
      propose d'enregistrer le code parental (donc de le remplir
      automatiquement pour l'enfant), et un parent sans enfant qui ne peut plus
      ni se déconnecter ni supprimer son compte. **C1, C2 et C8 ont un seul
      fichier pour cause** : `TokenField`, dans `apps/ios/Overlearn/Components.swift`.
- [x] 2026-12-08 — **I2 lot 2 : les sept corrections de la revue d'Ibrahima,
      plus l'instrumentation de l'authentification.** Brief ordonné par la
      session pilote, recopié verbatim dans
      `docs/brief-i2-lot2-sept-corrections.md` ; la source reste la revue
      d'Ibrahima (`docs/brief-i2-revue-ibrahima-et-corrections.md`, `e9aa795`).
      **Aucune migration**, PR #41 toujours en brouillon.
      Résultats, non résumés : `swift test` **170 tests, 18 suites, 0 échec** ·
      build de l'app **0 erreur**, et **0 avertissement** dans `apps/ios/Overlearn`
      comme dans `apps/ios/OverlearnKit` (les 218 restants sont tous dans les
      trois fichiers XCUITest, défaut connu et déjà consigné) · tests UI
      **21 tests, 4 ignorés — les captures —, 0 échec** · `pnpm guards` **0** ·
      `pnpm format:check` **0**.
      **Ce que la mesure corrige dans le brief, et ce n'est pas un détail de
      taille** : le brief dit « les **quatre** champs de code parental sont
      `isSecure` ». Il y en a **dix** (relevé exhaustif dans l'ADR 0063). Dix
      champs recevaient donc un clavier de LETTRES pour saisir quatre chiffres,
      et dix champs proposaient à iOS d'enregistrer le code parental comme un
      mot de passe — donc de le **remplir** ensuite d'un seul geste, à l'enfant
      qui tient le téléphone. Le verrou de l'ADR 0050 n'existait plus.
      **La valeur retenue et pourquoi pas l'autre** (ADR 0063) : un type de
      contenu **vide**, `UITextContentType(rawValue: "")`. iOS n'a pas de
      valeur « ce champ n'est rien » ; un type présent mais vide sort le champ
      de la famille « mot de passe » sans l'inscrire dans une autre.
      `.oneTimeCode` enlève bien la proposition d'enregistrement mais **la
      remplace par un autre remplissage** : la barre « Depuis Messages » et la
      recopie du dernier code SMS reçu — un code étranger à portée de doigt sur
      l'écran du verrou parental. **C'est le piège du sujet** : la valeur qui a
      l'air faite pour un code à chiffres est celle qui rouvre la porte. Le
      défaut du paramètre est le cas SÛR, pour qu'un champ ajouté sans y penser
      ne propose rien ; le mot de passe du compte, lui, garde son remplissage —
      un parent qui laisse son gestionnaire travailler en choisit un plus
      solide.
      **C3, et la parité vérifiée plutôt que supposée** : `firstChild` était
      rendu HORS de la machinerie `surface`, donc ni la porte du code ni
      l'espace parent n'étaient atteignables. Les deux routes partagent
      désormais la même surface, donc **`openParentArea()` reste le seul
      chemin** : pas de seconde porte à auditer. Vérifié dans le code du web et
      non d'après le brief : `/bienvenue/enfant` est bien rendu dans `Shell`
      avec `signedIn`, et `top-bar.tsx:59` pointe sur `/espace-parent`.
      **C6 — défilement plutôt que bannière à la carte, et voici l'argument** :
      le modèle porte UN refus, pas un par carte. Une bannière locale devrait
      deviner à quel geste le refus appartient, et deux cartes afficheraient le
      même message. On garde une source de vérité et on amène l'œil à elle.
      `PageScaffold` remonte jusqu'au titre dès que `ParentStore.messageTick`
      bouge. **Un compteur et non la clé** : deux refus IDENTIQUES à la suite —
      le même OL004 sur deux essais — ne changent pas la clé, donc ne
      déclencheraient aucun `onChange` ; l'écran remonterait la première fois et
      plus jamais, ce qui est justement le cas du parent qui réessaie.
      **C5 — et `run` avait DEUX défauts, pas un.** Le brief demandait de
      nettoyer `noticeKey` « au même endroit » qu'`errorKey`, c'est-à-dire à
      l'entrée de `run`. Fait tel quel, cela cassait le succès : `createChild`
      enchaîne sur `loadChildren` puis `loadRoute`, qui passent par `run` et
      auraient effacé « Profil enregistré. » avant qu'il paraisse. Et le
      nettoyage à l'entrée était faux dans l'autre sens aussi : **un simple
      rechargement d'écran effaçait un refus que le parent n'avait pas encore
      lu.** D'où la correction réelle : les deux bannières s'effacent au début
      d'un **geste** (`beginGesture`), `run` n'efface plus qu'**au succès** (ce
      qui a réussi a le droit d'effacer le refus d'avant), et un succès posé
      POUR l'écran d'arrivée voyage **une fois** — « Profil supprimé. » se lit
      sur la liste où le formulaire renvoie, « Réglages enregistrés. » sur
      l'écran qui ne bouge pas. Six tests neufs tiennent les deux sens.
      **Ce qui n'est pas corrigé et qui est relevé** : `StatusMessage` ne
      s'ANNONCE pas. Son commentaire affirmait le contraire ;
      `.accessibilityAddTraits(.isStaticText)` dit à VoiceOver comment lire
      l'élément quand on l'y amène, il ne déclenche aucune annonce. Le
      défilement règle le cas de l'œil, pas celui de l'oreille : annoncer
      demande `UIAccessibility.post(notification: .announcement, …)`, donc un
      essai réel avec VoiceOver. Le commentaire a été corrigé pour cesser de
      mentir ; l'annonce est un lot à soi, pas une ligne posée à l'aveugle.
      **Les captures, et ce qu'elles ne prouvent pas.** Neuf captures dans
      `docs/screens/ios/i2-lot2/`, toutes prises sur le **faux client** (le
      simulateur `iPhone 17e`, `TEST_RUNNER_OL_CAPTURE=1`) : aucun écran de ce
      lot ne s'atteint sans connexion, donc aucune n'a été prise contre la
      Recette, et rien n'a été lancé contre elle. C0
      (`c0-avant-reconnexion`, `c0-apres-reconnexion`), C3
      (`c3-premier-enfant-avec-sortie`, `c3-espace-parent-sans-enfant`,
      `c3-suppression-de-compte-atteinte`) et C6
      (`c6-avant-le-geste-bas-de-page`, `c6-apres-le-refus-remonte`) montrent
      bien ce qu'elles annoncent.
      **C1 et C2 ne sont PAS prouvés par l'observation**, et c'est le point du
      brief qui n'est pas tenu. Le simulateur piloté par `xcodebuild` croit
      qu'un clavier matériel est branché : iOS ne dessine aucun pavé, donc la
      capture ne peut montrer ni le clavier numérique ni l'absence de rangée de
      remplissage. Le débrancher demandait `Simulator.app`, qui **n'existe plus
      dans Xcode 27** sur cette machine — remplacé par `DeviceHub`, qui ne lit
      pas `ConnectHardwareKeyboard`. Trois essais (préférence du domaine
      `com.apple.iphonesimulator`, redémarrage du simulateur, recherche de
      `Simulator.app` dans tout le paquet Xcode) ont échoué. Le relevé
      `c1-c2-releve-du-clavier.txt` porte donc « OBSERVATION NON FAITE » en
      tête, pour qu'un résultat vide ne passe jamais pour un résultat propre.
      Ce qui tient la place : le **geste 3** de
      `docs/ios/i2-seconde-recette.md`, et une **barrière neuve dans le test**
      qui relève les touches du clavier et échoue si l'une s'appelle « Mots de
      passe », « Passwords », « Depuis Messages », « From Messages » ou
      « AutoFill » — vide aujourd'hui, preuve le jour où ce test tourne là où un
      pavé se dessine.
      **Un défaut trouvé en prenant les captures** : le test C3 attendait la
      porte du code après « Espace parent ». C'était le test qui avait tort, pas
      l'application : `createPin` pose le drapeau de déverrouillage, et
      redemander le code deux secondes après l'avoir créé serait le défaut.
      Corrigé dans le test, avec la raison écrite à côté.
- [x] 2026-12-08 — **I2 — C0 : « Me reconnecter maintenant » ferme la session
      sans que l'écran bouge.** Mesuré le 2026-12-08 à 4:51. Le bouton est touché, rien
      ne change à l'écran ; mais la session EST fermée — relancer l'app ouvre
      sur « Se connecter ». L'app était donc **déconnectée côté serveur et
      connectée côté écran**.
      _Cause_ : `ParentStore.signOutForFreshLogin()` (`ParentStore.swift:577`)
      appelle `auth.signOut()` **directement sur la passerelle**, en
      contournant `AccountSession`. Or c'est `AccountSession.signOut()`
      (`AccountSession.swift:64`) qui pose `state = .signedOut`, et c'est cet
      état que l'app observe. Le `try?` avale en plus l'échec éventuel.
      Deux sites : `SettingsViews.swift:290` et `PinGateView.swift:189`.
      **Ce qui rend ce constat grave, c'est l'assemblage** : la base refuse
      (OL004), le refus s'affiche hors de vue (C6), et le seul bouton de
      secours ne montre rien (C0). Le parcours de suppression de compte n'a
      donc **aucune sortie praticable** — ce que la règle 5.1.1(v) de l'App
      Store exige d'offrir. Aucun test existant ne pouvait l'attraper : chacun
      vérifie une pièce, le défaut n'est que dans leur rencontre.
      **Corrigé dans le lot du 2026-12-08** : `ParentStore.signOut(_ session:)`
      est désormais **le seul** chemin de déconnexion de l'application. Il
      ferme les trois drapeaux, appelle `AccountSession.signOut()` — donc
      change l'état que l'application observe — et **reporte** le refus
      éventuel sur `store.errorKey`, là où les écrans de l'espace parent le
      lisent. `signOutForFreshLogin` a disparu.
      **Le défaut était à QUATRE endroits, pas deux.** `ParentAreaView` et
      `StaffOnWebView` faisaient le bon geste à la main ; `signOutForFreshLogin`
      et **`deleteAccount`** appelaient la passerelle en direct. Le pire était
      donc celui que la revue n'avait pas vu : un compte **réellement
      supprimé** laissait l'application dans l'espace parent d'un compte
      inexistant. Trois tests le tiennent, dont « UNE DÉCONNEXION REFUSÉE SE
      DIT, au lieu de disparaître dans un try? ».
- [x] **PR G — la dérivation d'une série est descendue en SQL** (fait le
      2026-12-09) (branche `feat/pr-g-serie-en-sql`). Quelles questions une
      série pose selon son `kind`, laquelle est réglée (correcte, sautée, ou
      essais épuisés) et laquelle est en cours : ces trois règles étaient
      écrites DEUX fois, dans le rendu de la page web et dans
      `PracticeSeries.swift`, et Kotlin en aurait fait une troisième. Elles sont
      maintenant dans `practice_session_view` (migration `20261209120000`), avec
      **14 épreuves pgTAP** qui les tentent par la porte publique : la série
      d'une autre famille, une série inventée, un brouillon, une question
      dépubliée en cours de série, et le plafond d'`app_settings` changé sous
      les pieds du client. Les deux clients sont dessus et ne déduisent plus
      rien : le web fait **un** appel au lieu de trois,
      `PracticeSeries.swift` est devenu un décodeur, et `practiceTypes`,
      `isSettled`, `AttemptSessionState` et `AttemptItemState` ont disparu.
      **Un défaut corrigé en passant** : la relecture après une réponse relisait
      l'état mais gardait les questions de la première lecture, donc une
      question dépubliée en cours de série restait affichée jusqu'à ce que
      `record_attempt` la saute. **La migration n'est pas appliquée par cette
      session** : le workflow de déploiement l'applique après fusion (ADR 0064).
      Détail dans `docs/ios/logique-a-deplacer.md`, section « PR G ».

- [x] **A3 Android, partie lecteur : appeler `practice_session_view`.** La
      fonction existe depuis PR G et rend la liste ordonnée, l'état de chaque
      question et celle qui est en cours. Kotlin n'a donc **aucune** de ces
      trois règles à écrire : un décodeur, et c'est tout. `attempt_session_state`
      reste en base pour ce qu'Android en fait aujourd'hui, mais le lecteur
      d'exercice ne doit pas être construit dessus. _Relevé par la session iOS
      en livrant PR G, le 2026-12-09._
      — vérifié le 2026-12-10 :
      `apps/android/app/src/main/kotlin/fr/overlearn/app/donnees/PasserelleEnfant.kt:282`
      appelle `practice_session_view` ; le décodeur est
      `apps/android/core/src/main/kotlin/fr/overlearn/core/enfant/SerieModels.kt:236`.

- [ ] **I2 — LA SESSION QUI S'EFFACE TROIS MINUTES APRÈS AVOIR ÉTÉ ÉCRITE.**
      Troisième tentative de suppression de compte, le 2026-12-08 à 5:18, après
      qu'Ibrahima a saisi son mot de passe lui-même. La trace du trousseau, sans
      interprétation :
      `05:18:50 SecItemAdd` (connexion, session écrite) · `05:19:39
Delete/Add ×2, Delete` (code parental validé, drapeaux posés) ·
      **`05:21:43 SecItemDelete ×4, AUCUN Add`** · `05:22:11 REFUS
authorised() raison=aucun jeton d'accès (session absente)`.
      Relance : l'app ouvre sur « Se connecter ». La session avait donc bien
      disparu — pendant que je saisissais le code parental, sans aucun geste de
      déconnexion.
      **Établi** : zéro erreur `-34018` sur toute la séquence. Le correctif
      `f2dc6bf` tient, ce n'est pas une rechute du trousseau.
      **Non établi, et pas inventé ici** : ce qui a déclenché les quatre
      `SecItemDelete`. `DiagnosticLog` ne couvre que `ParentGateway` et
      `ParentStore` — l'APRÈS-connexion. Elle ne voit ni `AccountSession`, ni
      `AuthGateway`, ni l'écriture de session de `supabase-swift`.
      → **L'instrumentation est posée (lot du 2026-12-08), la séquence reste à
      rejouer.** Nouvelle catégorie de journal `session`, DEBUG seulement :
      `AccountSession` (relecture, connexion, déconnexion, et les appels
      ignorés parce qu'un autre était en vol), `SupabaseAuthGateway` (les six
      appels, avec le code GoTrue revenu) et **le trousseau lui-même** —
      `ObservedAuthStorage` enveloppe `defaultLocalStorage` et journalise
      écriture, lecture et effacement, par clé.
      **Pourquoi l'enveloppe du trousseau change quelque chose** : la trace du
      8 décembre a été lue DEPUIS L'EXTÉRIEUR, dans le journal du système, où
      l'on voit des appels `Security` sans savoir qui les demande —
      `supabase-swift` efface aussi la session quand un rafraîchissement de
      jeton échoue, et rien ne distinguait cela d'une déconnexion voulue. Les
      lignes de l'enveloppe arrivent entrelacées avec `etat-connexion`,
      `etat-deconnexion` et `jeton` dans la même catégorie : **l'ordre devient
      lisible**, et l'ordre est toute l'information.
      Aucune valeur n'est journalisée : les données du trousseau sont réduites
      à un nombre d'octets. Le mode de lecture est dans
      `docs/ios/i2-seconde-recette.md`.
      **Toujours pas établi, et toujours pas inventé** : ce qui a déclenché les
      quatre `SecItemDelete`. L'instrumentation nommera l'appel ; elle n'a
      encore jamais écrit une ligne contre la Recette.
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [ ] **I2 — finir la suppression du compte jetable.** Les quatre garde-fous du
      client passent ; la base refuse avec **OL004 (« connexion de moins de 300
      secondes »)**, ce qui est le bon comportement. Reprendre demande de
      toucher « Me reconnecter maintenant » puis **de taper le mot de passe** :
      aucun agent ne le fait (`apps/ios/Config/Local.xcconfig`). **Reste donc à
      vérifier, en trente secondes, par Ibrahima** : que `delete_account`
      efface bien tout en cascade. Le compte `ios.recette@test.overlearn.fr`
      existe toujours sur la Recette, avec un enfant « QA » créé pour sortir du
      piège du constat C3.
      **Les lectures qui le prouvent sont écrites** (`docs/ios/i2-seconde-recette.md`),
      et elles tiennent avec les seules voies qu'autorise l'ADR 0062 — **pas
      l'éditeur SQL, qui y est interdit lectures comprises** : (1)
      `account_deletion_events` en REST, lisible par un `admin`, qui est la
      seule trace à **survivre** à la suppression et qui porte le nombre
      d'enfants emportés ; (2) `children?parent_id=eq.<UUID>` qui doit rendre
      `[]`, l'UUID étant relevé AVANT dans l'onglet Authentication ; (3) une
      tentative de reconnexion qui doit répondre `invalid_credentials`.
      **Pourquoi trois lectures suffisent pour treize tables** : la cascade
      n'est pas un comportement de la fonction — `delete_account` ne fait qu'un
      `delete from auth.users` — c'est une contrainte du schéma. Les treize
      tables de la chaîne sont déclarées `on delete cascade`, et une clé
      étrangère **interdit** qu'une tentative ou un badge référence un enfant
      disparu : il n'existe aucun état où `children` serait vide et `attempts`
      peuplée. Relevé fait à cette occasion : les seules références sans
      cascade sont **sept colonnes d'auteur** en `on delete set null`, toutes
      sur du contenu ou de l'audit, et sans effet pour un compte famille.
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [ ] **Décisions d'Aïda issues de la recette I2** (rien ne bouge sans elle) :
      (a) ~~il manque une **troisième teinte de piste**~~ — **le défaut est
      corrigé le 2026-12-08 sans attendre Aïda** : `subject.c` reprend la paire
      de `subject.a` (`track.bg` + `track.fill`), donc plus aucun anneau plein
      sur une matière jamais commencée, en clair comme en sombre. L'or ne
      pouvait pas devenir le remplissage d'une piste claire — **1,05:1** sur
      `track.bg` et **1,19:1** sur `track.bg-alt`, quand un graphique non
      textuel demande 3:1 (WCAG 1.4.11). **Ce qui reste pour Aïda** : les
      anneaux tournent maintenant sur **deux** teintes et non trois ; une
      troisième teinte de piste claire reste sa décision. Chiffres et captures
      dans `docs/recette-i2-ios-2026-12-08.md`. (b) « Pour confirmer, saisissez **SUPPRIMER** » demande
      d'écrire un mot en capitales, contre les règles dys — le texte est dans
      `ui_strings`, donc la barrière CI `lisibilite-dys` ne le voit pas.
      **Trois options écrites pour elle**, avec ce que chacune coûte en sûreté
      du geste, dans `docs/ios/i2-c9-c10-propositions.md` : `supprimer` en
      minuscules (recommandée), le prénom du parent (plus sûr, mais **coûte une
      migration** : le mot cesse d'être une constante de `ui_strings`), ou
      garder `SUPPRIMER` **en l'assumant par écrit**. Dans les trois cas le
      geste reste un ACTE à recopier, et le mot reste dans la langue du COMPTE
      (ADR 0055) — le trou `{word}` ne se remplit pas dans la phrase.
      **Le trou de la barrière est mesuré** : la règle `lisibilite-dys` lit
      `.ts`, `.tsx` et `.css` et cherche une MISE EN FORME (`text-transform:
uppercase`). Elle ne lit ni `fallback.fr.json` ni les migrations
      `ui_strings`, c'est-à-dire ni l'un ni l'autre des deux endroits où les
      textes sont écrits. Une barrière qui ne regarde pas la source rassure
      sans protéger. Deux façons de la fermer, à décider à part : l'étendre au
      corpus avec une liste d'exceptions (les sigles — CGU, RGPD, CP, CM1 —
      sont légitimes et nombreux), ou la poser **à l'écriture, dans
      l'administration**, là où la syntaxe ICU est déjà vérifiée (OL061 à
      OL063).
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [x] 2026-12-08 — **`ParentAreaUITests` : 13 tests, 0 échec**, vérifié dans le
      bundle de résultats (`Test-Overlearn-2026.12.08_3-37-32.xcresult`) et non
      sur la seule sortie console. La classe ENTIÈRE a tourné, et c'était le
      bon arbitrage : les douze voisins n'avaient pas tourné depuis `a575dc1`,
      alors qu'ils portent le `scenePhase` du point 7 et les écritures qui
      relisent leur ligne au point 9. Un test isolé vert n'aurait rien dit
      d'eux.
- [ ] **UI — l'anneau de la TROISIÈME matière ment en clair et disparaît en
      sombre. Il manque une couleur à la charte : décision d'Aïda, pas
      correctif.** Trouvé le 2026-12-08 en REGARDANT les captures du parcours,
      alors qu'on y cherchait des titres manquants.
      **Le symptôme, sur la carte de Lina** : « **Pas encore commencé** » sous
      un anneau **plein et sombre**, pendant que son français — **9 bonnes
      réponses sur 12** — n'est rempli qu'aux trois quarts. La matière où elle
      n'a rien fait a l'air plus avancée que celle où elle a fait l'essentiel.
      Un parent qui passe trois secondes sur l'écran lit l'inverse de la
      vérité.
      **La cause, une seule ligne**, lue dans `tokens.json` et dans le fichier
      généré, pas supposée :
      — au 2026-12-10, il reste : le défaut est corrigé —
      `packages/design-tokens/tokens.json` fait reprendre à `subject.c.track-bg`
      et `subject.c.track-fill` la paire de `subject.a`, donc plus aucun anneau
      plein sur une matière jamais commencée. Seule la troisième teinte de piste
      claire reste à Aïda. Même défaut que le point (a) de « Décisions d'Aïda
      issues de la recette I2 ».

      ```
      subject.a.track-bg  →  {semantic.color.track.bg}         ← un ton de PISTE
      subject.b.track-bg  →  {semantic.color.track.bg-alt}     ← un ton de PISTE
      subject.c.track-bg  →  {semantic.color.surface.inverse}  ← un ton de SURFACE
      ```

      La troisième est la seule à peindre son anneau de FOND avec une couleur
      de surface. `surface.inverse` vaut l'indigo en clair et l'indigo profond
      en sombre : dessiné en anneau, il remplit le cercle d'un côté et se
      confond avec la carte de l'autre. **En clair il ment, en sombre il
      disparaît — une seule cause, deux symptômes.**
      **La vue est juste.** `SubjectRing` trace le fond, puis la progression
      seulement si `ratio > 0`, avec le commentaire qui explique pourquoi (un
      trait de longueur nulle à bout arrondi dessinerait un point qui se lit
      comme un début). C'est la CORRESPONDANCE du token qui est fausse.
      **Pourquoi ce n'est pas corrigé, et pourquoi la réparation évidente est
      fausse** : remplacer par `track.bg` ferait cesser le mensonge mais
      donnerait **le même fond à deux matières** — on ne distinguerait plus
      l'anglais du français. Il faut un **troisième ton de piste** tenant l'AA
      en clair ET en sombre, et il n'existe pas dans la charte v2. `CLAUDE.md`
      est explicite : « Ne pas inventer de couleur : une couleur qui manque se
      décide avec Aïda. »
      **Pourquoi aucune barrière ne pouvait l'attraper** : la barrière de
      contraste vérifie des couples `fg`/`bg` du corpus de tokens. Ici les
      contrastes sont bons — c'est le SENS qui est faux. Un anneau vide lu
      comme un anneau plein n'est pas un défaut de contraste, et aucun contrôle
      automatique du dépôt ne le voit. Il fallait des yeux sur une image.

- [ ] **I2 — ce qui attend Ibrahima** : (0) **la capture web du tableau de bord
      parent manque** : la seule capture de `/espace-parent` montre la porte du
      code, donc la planche de parité de cet écran n'est pas une comparaison.
      Il faut une capture prise par quelqu'un qui a le code — aucun agent ne
      tape de mot de passe. (1bis) **une SEPTIÈME clé, elle vraiment absente :
      `route.failure.title`**, le titre de l'écran d'échec d'aiguillage. Ce
      n'est pas une clé qui manque à l'exécution : `RouteFailureView` a été
      écrit **sans aucun titre**, là où les treize autres écrans du parcours
      parent passent par `PageScaffold(titleKey:)`. Le nom de la clé est une
      **proposition**, le texte est à Aïda, et **rien n'a été branché** —
      brancher une clé absente rend une chaîne vide en Release, donc l'écran
      resterait aussi vide en ayant l'air traité
      (`docs/ios/i2-cles-manquantes.md`). (1) **six clés `ui_strings` manquantes**
      (`licences.title`, `licences.intro`, `licences.menu`,
      `billing.ios.readOnly`, `staff.onWeb.title`, `staff.onWeb.body`) — textes
      français **semés par la migration du 7 décembre et tirés dans le repli**
      (`docs/ios/i2-cles-manquantes.md`) : il reste à Aïda à les **reformuler**
      dans l'admin si les miens ne lui conviennent pas, et à y ajouter les
      icônes dans `licences.intro`, qui ne parle que des polices. (2) **boîte de
      confirmation : corrigée** (passage en `.alert`, les deux boutons rendent,
      capture `confirmation-de-suppression-light.png`). Reste une question de
      goût dans `docs/ios/i2-boite-de-confirmation.md` : faut-il **aussi** un
      « Annuler » sur l'écran lui-même ? Mon avis est non — la flèche de retour
      en tient lieu, et un second « Annuler » dilue l'accent unique. (3) **le tableau de bord parent (S3)** : rien à
      chronométrer en I2, la question se rouvre au début de **I3** —
      `docs/ios/i2-tableau-de-bord.md`. (4) **la connexion réelle n'a toujours
      pas été jouée** : l'`xcconfig` est vide (même point qu'en I1). (5) **la CI
      ne contrôle rien sur cette PR** : le job `changes` porte
      `if: github.event.pull_request.draft != true`, donc une PR en brouillon
      saute tout, et le job iOS prévu par l'**ADR 0054** n'existe toujours pas —
      la sortie `ios` du filtre n'est consommée par personne. Les suites iOS ne
      tournent donc que sur le Mac d'Ibrahima. À traiter hors I2.
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [ ] **Deux choses qui demandent Ibrahima, à la fin de I1** : 1. **le Team ID** (dix caractères, App Store Connect -> Membership) —
      la clé `DEVELOPMENT_TEAM` est posée et vide dans
      `apps/ios/Config/Overlearn.xcconfig` ; ce n'est pas un secret, mais
      personne ne doit la deviner. Sans elle, les compilations de simulateur
      peuvent tourner avec `CODE_SIGNING_ALLOWED=NO` — ce qui suffit pour
      compiler et pour des captures, mais **pas pour un parcours réel** :
      mesuré le 2026-12-08, le trousseau est alors injoignable (`-34018`,
      `errSecMissingEntitlement`), donc aucune session n'est conservée. Une
      recette se fait sur une compilation signée « Sign to Run Locally », qui
      ne demande aucun Team ID. Le Team ID reste nécessaire à partir de I7
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [ ] **Brancher Xcode Cloud sur le dépôt ?** Cela donne à Apple un accès en
      **lecture** à `overlearn00/over-learn` par l'application GitHub d'Xcode
      Cloud. **C'est la décision d'Ibrahima, pas une étape de I1** (ADR 0054),
      et il y a maintenant un projet qui compile à lui montrer
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [ ] **L'adresse du projet Supabase de recette et la clé publiable** ne sont
      pas dans le dépôt : `OVERLEARN_SUPABASE_HOST` et
      `OVERLEARN_SUPABASE_PUBLISHABLE_KEY` sont vides dans l'`xcconfig`. Les
      deux valeurs sont **publiques** (Supabase -> Project Settings -> Data API
      et API Keys). Tant qu'elles manquent, **la connexion réelle n'a pas pu
      être essayée**. L'application a bien démarré dans le simulateur et
      affiché son écran de connexion (captures dans `docs/screens/ios/i1/`),
      mais l'aller-retour avec GoTrue n'a pas été joué
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [x] **Avant I2** : PR **D** (`children_for_device` / `child_for_device`) et
      PR **E** (`delete_account` vérifie le mot de confirmation) —
      `docs/ios/logique-a-deplacer.md`. **PR 32 écrite et auditée le
      2026-11-29, EN ATTENTE DE FUSION** : rien ne sera fusionné avant que la
      CI reparte (décision d'Ibrahima). Contenu : les deux fonctions de lecture
      portent le filtre `parent_id = auth.uid()` dans leur corps, `delete_child`
      est nouvelle, les deux suppressions demandent le code parental par
      `verify_parent_pin`, la porte directe est fermée (DELETE retiré à
      `authenticated`), et le mot attendu est refusé s'il fait moins de trois
      caractères après `btrim` — correctif de l'audit d'Ibrahima, parce qu'une
      ligne `ui_strings` vidée depuis l'admin aurait vidé la garde. Codes OL067
      et OL068 ; ADR 0055. Vérifié sur base fraîche : 654 pgTAP, 143 parcours,
      3 webhook, aucune dérive, `typecheck` vert — les sorties réelles sont
      collées sur la PR
      — vérifié le 2026-12-10 : PR #32 fusionnée le 2026-12-02.
- [x] 2026-11-29 — **Brief « mode gratuit et compte Apple » reçu et recopié
      verbatim** dans `docs/brief-mode-gratuit-et-apple.md` : le projet reste
      sur le quota gratuit d'Actions, toute PR s'ouvre en brouillon, iOS se
      compile en local, et le compte Apple Developer payant existe déjà
- [x] **Réduire la consommation d'Actions** (PR 33, branche
      `claude/ci-moins-de-minutes-1a3b3b`, **brouillon, en attente de
      fusion**) : la CI ne se rejoue plus sur `main` quand l'arbre fusionné
      porte déjà un marqueur de passage complet (comparaison d'ARBRES Git, pas
      de SHA de commit), le filtre de chemins sort du YAML dans un script testé
      sur 19 cas sans Actions, `concurrency` corrigé — l'ancienne clé faisait annuler la CI
      d'une fusion par la suivante — et `e2e` tourne désormais aussi quand la
      détection tombe. Mesuré : 37 → 22 min par cycle PR web + fusion. ADR 0056.
      **Mode gratuit ajouté le 2026-11-29** (ADR 0057) : les jobs sautent tant
      que la PR est un brouillon, `ready_for_review` déclenche l'exécution
      unique, rapport Playwright gardé 3 jours (marqueurs 30), et
      `docs/environnements.md` gagne une section « Budget de minutes ».
      **Rien n'y est vérifié par une exécution d'Actions** : à relire à la main,
      et à faire passer la CI EN PREMIER quand le quota repart
      — vérifié le 2026-12-10 : PR #33 fusionnée le 2026-12-02.
- [x] **Quota gratuit d'Actions** : aucune PR n'est vérifiée par GitHub tant
      qu'il n'est pas revenu. Décision d'Ibrahima : on travaille en local, suite
      complète jouée à la main et collée dans la PR, **aucune fusion** avant que
      la CI reparte. **L'ordre à tenir quand il repart**, sinon la PR 32 n'aura
      jamais de CI — la version de `ci.yml` qui s'applique à une PR est celle de
      SA branche, et celle de la PR 32 n'écoute pas encore `ready_for_review` :
      (1) marquer la **PR 33** prête → une exécution, c'est elle qui éprouve le
      mécanisme ; (2) fusionner en local, pousser `main` ; (3) fusionner `main`
      dans la branche de la **PR 32** ; (4) la marquer prête → une exécution ;
      (5) fusionner en local
      — vérifié le 2026-12-10 : l'ordre a été tenu — PR #33 fusionnée le
      2026-12-02, puis PR #32 — et le quota ne borne plus rien depuis le passage
      du dépôt en public ; exécution `CI` 48435582602 verte sur une PR le
      2026-12-09.
- [x] 2026-11-29 (fusionnée, vérifié le 2026-12-09) — **Avant I3** : PR **B** (`record_attempt` gagne
      `p_skip_if_unpublished`) et PR **C** (`start_attempt_session` lit le
      niveau de l'enfant). **PR 34 écrite et auditée le 2026-11-29, BROUILLON,
      EN ATTENTE DE FUSION** : une question dépubliée sous les yeux d'un enfant
      est sautée par la base elle-même (`outcome = 'skipped'`, `auto_skipped`),
      en une transaction, et l'action serveur perd sa reconnaissance d'OL012 ;
      le niveau d'une série vient de `children.level_code` et un niveau annoncé
      différent est refusé (**OL069**), la filiation (OL010) étant vérifiée
      AVANT le niveau pour ne pas renseigner un appelant sur le niveau d'un
      enfant qui ne le regarde pas. Défaut de `p_skip_if_unpublished` laissé à
      `false` : le passer à `true` aurait laissé verts les tests 92, 93, 96 et
      B6, qui éprouvent un refus. ADR 0058. **Audit de la session principale,
      contrôles rejoués sur base fraîche** : 636 pgTAP (614 avant, 22 nouveaux),
      `db lint` sans erreur, aucune dérive (types, repli fr, schéma de contenu),
      `pnpm verify` vert. Deux points à savoir, aucun bloquant : l'action
      d'entraînement gagne une navigation (OL010 renvoie à « qui joue ? », ce
      que faisait la lecture de `children` retirée), et un test de
      positionnement refuse aussi un niveau différent — le jour où « essayer le
      niveau suivant » sera décidé, OL069 devra faire une exception pour
      `kind = 'placement'`
- [x] **Avant I4** : PR **A** (`set_reading_preferences`, bornes et fusion en
      base). SQL, **arrêt pour audit**. **Écrite le 2026-11-29** (branche
      `claude/sql-preferences-de-lecture-41f790`) : les cinq `clamp` et la
      liste des polices quittent `apps/web` pour une fonction
      `SECURITY INVOKER`, un argument à `null` laisse sa clé inchangée — ce qui
      ferme la course entre deux appareils que la fusion « lire, modifier,
      réécrire » côté client laissait ouverte —, un nombre hors bornes est
      ramené, une police (**OL070**) ou un thème (**OL071**) hors liste est
      refusé, et la fonction rend `null` sans rien dire quand aucune ligne
      n'est touchée. `setThemeAction` perd sa lecture préalable et n'envoie que
      `p_theme` ; `lib/reading.ts` ne garde que ses valeurs de présentation.
      20 tests pgTAP (`C2_reading_preferences.sql`), ADR 0059.
      **VÉRIFIÉE en local le 2026-11-29**, la CI ne tournant pas (quota
      Actions) : `db reset` exit 0, `db:test` **Files=34, Tests=634, PASS**
      (les 614 de la branche plus les 20 du lot), `db:types` 3 insertions —
      la seule signature ajoutée —, `db:schema-drift` exit 0, `i18n:pull`
      1105 textes et 2 lignes nouvelles (OL070, OL071), `verify` exit 0, et
      les 5 parcours de `18-theme.spec.ts` et `06b-app-enfant.spec.ts`
      passés, dont « le thème de l'enfant est rangé avec son confort de
      lecture » qui porte exactement sur le code changé. Un défaut trouvé au
      passage : la fixture rangeait trois profils sous un seul compte alors
      que `max_children_per_account` vaut 2 — corrigé en donnant un
      troisième compte, pas en desserrant la limite. PR en **brouillon**,
      rien de fusionné.
      **Audit d'Ibrahima, deux correctifs ajoutés le 2026-11-29 :** (1) la
      migration est renommée `20261129120000` — elle portait la même version
      que celle du lot 1, et `supabase db push` aurait échoué sur le doublon
      le jour où les deux arrivent sur `main` ; une barrière
      `version-de-migration-en-double` est ajoutée à `pnpm guards`. (2) le
      commentaire « seule cette fonction écrit cette colonne » était un
      souhait : `authenticated` gardait `update` sur toute la table
      `children`, donc les bornes étaient contournables sans passer par la
      fonction. L'UPDATE est révoqué puis rendu colonne par colonne sauf
      `reading_preferences`, et la fonction passe en `security definer` avec
      `parent_id = auth.uid()` écrit dans son `where`. 7 assertions pgTAP de
      plus (27 au total).
      **Vérifiés en base** (par la session principale, `supabase start`
      ayant été refusé ici par le classificateur de permissions) : `db reset`
      exit 0 et **117 migrations**, `db:test` **Files=34, Tests=641, PASS**
      — 634 avant le durcissement, 641 après —, `db:types` sans dérive,
      `db:schema-drift`, `guards` et `verify` exit 0, et les **5 parcours
      rejoués APRÈS la révocation du privilège** (11,4 s), ce qui est le
      point : la révocation était exactement ce qui pouvait casser ce chemin
      à l'exécution sans qu'aucun test SQL ne le voie
      — vérifié le 2026-12-10 : PR #35 fusionnée le 2026-12-02 ; ADR 0059.
- [ ] **À confirmer au début de I1** (et non supposé dans l'ADR 0046) : la part
      réelle du parc sous iOS 17+ dans App Store Connect, et la liste
      d'appareils d'iPadOS 18 dans Xcode. L'argument retenu est l'iPad de 6ᵉ
      génération (2018), qu'iPadOS 17 accepte encore. **Si la lecture le
      contredit, l'ADR 0046 est à réviser, pas à contourner.** À noter : ce
      poste n'a **aucun simulateur iOS 17 ou 18** installé (seulement iOS 27),
      donc I1 a vérifié la compilation contre la cible 17.0, mais n'a exécuté
      que sur iOS 27
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [x] 2026-11-29 — **Compte Apple Developer payant** : Ibrahima l'a déjà. Le
      plan iOS le plaçait en I7 ; il est disponible maintenant, donc Xcode Cloud
      et ses heures de calcul incluses aussi (ADR 0054 révisé)
- [x] **Candidat pour plus tard** : une barrière « rien en dur » côté Swift.
      `scripts/check-no-hardcoded.mjs` ne lit que `.ts`, `.tsx`, `.css`, `.js`,
      `.mjs` et `.sql` : rien n'empêche aujourd'hui un `Color(` ou un nombre nu
      dans un `padding` sous `apps/ios/Overlearn/`, sinon la relecture de PR
      — vérifié le 2026-12-10 : la barrière existe —
      `scripts/check-no-hardcoded.mjs` porte `couleur-en-dur-swift` (l. 326),
      `taille-en-dur-swift` (l. 348), `espacement-en-dur-swift` (l. 356),
      `lisibilite-dys-swift` (l. 398) et `propriete-physique-swift` (l. 414), plus
      quatre règles `.kt`.

## Fait

### Design v1 — charte graphique v2 appliquée (branche `design-v1`, 2026-11-08)

- [x] **Charte v2 dans `tokens.json`** : indigo, indigo profond, encre, corail,
      corail doux, lilas, or, papier, carte, ligne translucide, teinte crème des
      panneaux. Couleurs d'état de la charte (succès, erreur, attention, info),
      huit teints de peau numérotés, cinq palettes vestimentaires. Trois couches
      conservées, une seule palette, deux modes. 92 paires de contraste
      vérifiées en AA, clair et sombre (ADR 0038)
- [x] **Trois thèmes provisoires supprimés** : `/dev/themes`,
      `lib/design-theme.ts`, le cookie `ol_design_theme` et le drapeau
      `OVERLEARN_DEV_THEMES`
- [x] **Fraunces auto-hébergée** (titres et moments clés uniquement), à côté de
      Lexend, Atkinson Hyperlegible et OpenDyslexic. Aucun appel à un CDN de
      polices ; licences OFL dans `apps/web/app/fonts/licences/`
- [x] **Règles dys de la charte tenues par la CI** : barrière `lisibilite-dys`
      — ni texte justifié, ni italique, ni capitales dans le code applicatif
- [x] **Logotype** « Over’learn » en Fraunces, apostrophe corail, trois
      variantes de fond. Le nom vient de `ui_strings`, jamais du code
- [x] **Avatar refait** : huit teints, cinq palettes de tenue, formes rondes et
      contours doux, sans visage. Deux défauts corrigés au passage —
      `@theme static` (Tailwind supprimait les tokens non utilisés par une
      classe) et `style={{ fill }}` au lieu de l'attribut `fill` (le `var()`
      d'un attribut de présentation n'est pas résolu : la forme tombait en noir)
- [x] **Accueil de l'élève et écran de lecture** construits d'après les
      maquettes, comparaisons côte à côte dans `docs/screens/design-v1/`
- [x] **Onglet « Cours »** : textes et leçons dans une seule bibliothèque,
      filtres par type et par matière, avancement affiché
- [x] **Type de contenu `lesson`** : schéma JSON versionné, table avec RLS,
      flux de publication, historique et restauration, éditeur avec aperçu
      téléphone, modèle CSV (une ligne par section), 35 tests pgTAP
- [x] **Pagination et avancement de lecture** : `paginate_body`,
      `resource_pages`, `reading_progress` (pages vues, pas un compteur),
      `resume_reading`, `child_library` — tout en base, pour que les trois
      clients découpent à l'identique (ADR 0039)
- [x] **Exercice du jour et série en cours** : `daily_exercise` (rotation par
      matière la moins récente) et `child_streak` (série vivante, pas la plus
      longue jamais atteinte)
- [x] **Toucher un mot pour l'écouter** (Web Speech API, rien ne sort de
      l'appareil). Les définitions restent fermées derrière un réglage
- [x] **Ton revu d'après la charte** : « Bien vu ! », « Pas tout à fait… »,
      jamais « Faux » ; le nom devient « Over’learn »
- [x] **Entrée en mode enfant qui revient à la page demandée** : sans cela,
      « Reprendre une ressource » faisait perdre sa page à l'enfant quand le
      verrou parental était encore ouvert
- [x] **Guide d'Aïda** (`docs/guide-admin.md`) et section « Entrer dans
      l'administration » du README
- [x] **Espace professeur — les deux maquettes d'Aïda (pages 3 et 4 du PDF),
      en composants partagés.** ⚠️ **LA LOGIQUE DU TUTORAT RESTE EN V2** :
      réservation, visioconférence, Stripe Connect, vérification des profils —
      rien n'est branché, rien n'est décidé. Ce qui existe : les briques
      (pastille de décompte, carte de revenus, carte de prochain cours, cartes
      de demande, carte de remplacement urgent, barre d'onglets, sélecteur de
      jour, lignes de créneau, liste à cocher, boutons à deux états) dans la
      bibliothèque commune, et une page d'aperçu `/dev/espace-professeur`
      fermée par défaut (`OVERLEARN_TUTOR_PREVIEW`), qu'aucun écran ne
      référence. Les montants perçus par un professeur viennent des réglages
      `tutor_rate_individual_cents` et `tutor_rate_group2_cents` — **non
      confirmés**

### Phase 4 — tests et simulation (fusionnée dans `main` le 2026-11-07, PR #9)

- [x] 2026-11-07 — **Outils de simulation dans `/admin/simulation`**,
      administrateur seul et comptes de test seulement, la base refusant tout
      compte réel : créer une famille de test (consentement et code déjà posés,
      donc jouable immédiatement), déplacer son heure en jours avec les DEUX
      dates affichées, « voir comme cet enfant » en lecture seule, remise à
      zéro du travail en gardant les profils (ADR 0033)
- [x] 2026-11-07 — **Les sept scénarios en Playwright**, de bout en bout :
      inscription/consentement/profil · avatar/positionnement/exercices/
      explications · sept jours d'affilée → badge → pièce d'avatar (par l'heure
      simulée) · abonnement souscrit/renouvelé/résilié/expiré · second enfant ·
      suppression du compte · import fautif puis corrigé, publié, visible côté
      enfant
- [x] 2026-11-07 — **Test de positionnement jouable** : les exercices de type
      `positioning` existaient depuis la phase 2a, publiés et sans écran pour
      les servir. Le test s'ouvre depuis l'entraînement, toutes matières
      confondues, et dit à l'enfant que son niveau ne change pas — la règle
      score → niveau suggéré reste à trancher avec Aïda
- [x] 2026-11-07 — **Injection de formule CSV neutralisée à l'export** : une
      cellule commençant par `=`, `+`, `-`, `@`, une tabulation ou un retour
      chariot est préfixée d'une apostrophe, et la relecture la retire. Un titre
      `=HYPERLINK(...)` s'exécutait sinon dans le tableur d'Aïda (ADR 0036)
- [x] 2026-11-07 — **Plafond de lignes à l'import** : réglage
      `content_import_max_rows`, deux mille par défaut, appliqué EN BASE à la
      validation comme à l'écriture (l'import tient dans une seule transaction)
- [x] 2026-11-07 — **Images réencodées avec `sharp`** au lieu d'un retrait de
      segments écrit à la main : tout ce qui n'est pas un pixel disparaît par
      construction, l'orientation EXIF est appliquée avant d'être jetée, le type
      enregistré est celui que le décodeur reconnaît, et une bombe de
      décompression est refusée avant allocation (ADR 0034)
- [x] 2026-11-07 — **Deux clés TOTP par compte d'équipe** et procédure de
      récupération écrite (`docs/recuperation-second-facteur.md`, ADR 0035) :
      avec une seule clé, un téléphone perdu fermait l'administration à son
      titulaire — et au dernier administrateur, à tout le monde
- [x] 2026-11-07 — **Défaut trouvé par les tests** : dans
      `content_import_row_errors`, un message d'erreur écrit littéralement
      faisait LEVER la validation (`anyarray || anyarray` choisi faute de type
      explicite) au lieu de la renseigner. Un titre vide — l'erreur d'import la
      plus banale — rendait donc une erreur et aucun rapport
- [x] 2026-11-07 — **Suppression du contenu de démonstration en un geste** :
      la fonction existait depuis la phase 0 et aucun écran ne l'appelait, donc
      elle ne servait à rien. Elle est maintenant dans `/admin/simulation`, avec
      le compte de ce qu'elle a supprimé
- [x] 2026-11-07 — **`docs/test-familles.md`** : comment mener une session avec
      cinq familles réelles (local ou préversion), ce qu'il faut observer, ce
      qu'il ne faut PAS regarder, et le questionnaire parent/enfant
- [x] 2026-11-07 — **Audit traité : une famille réelle ne devient pas un compte
      de test.** `setup_test_family` acceptait n'importe quel compte parent —
      tout vérifiait QUI appelle, rien ne vérifiait SUR QUOI. Quatre barrières :
      domaine d'adresse réservé (réglage), compte de moins de dix minutes sans
      enfant ni consentement ni abonnement, trigger sur `parents` qui refuse le
      passage par n'importe quel chemin (écriture directe comprise), et réglage
      `simulation_enabled` faux par défaut donc en production (ADR 0033,
      section « Durcissement »)
- [x] 2026-11-07 — **Défaut de mon propre fait, corrigé au passage** : les codes
      d'erreur OL051, OL052 et OL053 de la phase 4 n'étaient pas déclarés dans
      `lib/errors.ts`. Leurs textes existaient en base, mais l'écran affichait
      « quelque chose n'a pas fonctionné » à leur place
- [x] 2026-11-07 — **421 tests pgTAP** (dont 71 nouveaux) et **75 parcours
      Playwright** + 3 du webhook au vert

### Phase 3d — sécurité de l'équipe, import en masse, images (fusionnée dans `main` le 2026-11-07, PR #8)

- [x] 2026-11-07 — **Second facteur obligatoire pour l'équipe** : `is_staff()`
      ne rend vrai qu'en `aal2`, donc un mot de passe seul ne donne accès à rien
      — ni brouillons, ni écriture, ni écran d'administration. Écran
      d'inscription et de vérification dans `/admin/securite` (ADR 0029)
- [x] 2026-11-07 — **`content_publish_blocker` refermée** : elle était
      exécutable par n'importe quel compte connecté, et un faux JSON permettait
      de sonder quels textes et quels thèmes sont publiés
- [x] 2026-11-07 — **Import et export en masse** : modèle CSV par type de
      contenu, validation ligne par ligne EN BASE avec rapport avant écriture,
      import des lignes valides en brouillon dans une seule transaction
      (ADR 0030)
- [x] 2026-11-07 — **Images** : seau de stockage privé, lecture par URL signée
      limitée aux images publiées, types et taille contrôlés par le seau,
      métadonnées (GPS, date, appareil) retirées avant le dépôt, description
      obligatoire pour publier, sélecteur dans l'éditeur de textes et
      affichage côté enfant (ADR 0031)
- [x] 2026-11-07 — **Aperçu à la taille d'un téléphone** dans les éditeurs,
      avec les quatre crans de confort de lecture. Greffé sur le formulaire :
      son absence ne change rien à l'enregistrement (ADR 0032)
- [x] 2026-11-07 — **350 tests pgTAP** (dont 38 nouveaux) et **61 parcours
      Playwright** + 3 du webhook au vert. Les claims de tous les tests portent
      désormais `aal2`, sans quoi ils décrivaient une session à mot de passe
      seul

### Phase 3a — administration du contenu (fusionnée dans `main` le 2026-11-07, PR #5)

- [x] 2026-11-07 — **Garde de transition de statut** sur textes, exercices,
      thèmes et badges : `draft` → `review` → `published` → `archived`,
      dépublication permise, republication directe d'un archivé refusée
      (ADR 0024)
- [x] 2026-11-07 — **Contrôle de publication qui dit POURQUOI** : explication
      vide, texte rattaché non publié, thème non publié, badge sans règle. Le
      motif vient de la base et s'affiche avant le clic
- [x] 2026-11-07 — **Rôles de publication et d'archivage réglables**
      (`content_publish_roles`, `content_archive_roles`), `admin` obligatoire
      dans les deux
- [x] 2026-11-07 — **Restauration d'une révision** : réécrit le contenu, jamais
      le statut, et laisse une révision derrière elle. L'historique existait
      depuis la phase 0 sans moyen de s'en servir
- [x] 2026-11-07 — **Purge des révisions** par `pg_cron`, limite réglable
- [x] 2026-11-07 — **Administration web** : tableau de bord par statut, listes
      filtrables, formulaires une langue à la fois (ADR 0025), historique,
      thèmes
- [x] 2026-11-07 — **255 tests pgTAP** (dont 32 nouveaux) et **46 parcours
      Playwright** au vert

### Phase 3b — pilotage par l'administration (fusionnée dans `main` le 2026-11-07, PR #6)

- [x] 2026-11-07 — **Historique des textes d'interface**
      (`ui_string_revisions`) : le contenu en avait un depuis la phase 0, pas
      les libellés — alors que ce sont eux qu'on corrige le plus souvent
- [x] 2026-11-07 — **`ui_strings_edit_roles`** appliqué par trigger (OL036), et
      vue des traductions manquantes
- [x] 2026-11-07 — **Réglages qui se décrivent eux-mêmes** (`app_settings.editor`) :
      l'écran dessine le champ et ses bornes depuis la base, donc un réglage
      ajouté par migration apparaît sans redéploiement (ADR 0026)
- [x] 2026-11-07 — **Textes légaux figés une fois publiés** (OL037) :
      un consentement désigne une version, la réécrire viderait la trace de
      sens (ADR 0027)
- [x] 2026-11-07 — **Badges** : la règle se choisit dans une liste fermée,
      jamais de JSON à taper. **Pièces d'avatar** rattrapées par la garde de
      statut, oubliées en 3a
- [x] 2026-11-07 — **282 tests pgTAP** (dont 27 nouveaux) et **51 parcours
      Playwright** au vert

### Phase 3c — équipe, journal et assistance (fusionnée dans `main` le 2026-11-07, PR #7)

- [x] 2026-11-07 — **Journal d'audit** écrit par triggers, lecture `admin`,
      aucune écriture cliente, conservation réglable et purge nocturne
      (ADR 0028)
- [x] 2026-11-07 — **Équipe gérée par adresse** : on ne crée pas de compte à la
      place de quelqu'un (OL040) ; le garde-fou du dernier administrateur tient
- [x] 2026-11-07 — **Écran d'assistance** : état d'un compte famille, prénom et
      niveau des enfants, jamais leur travail. Chaque consultation est tracée
- [x] 2026-11-07 — **Validation des réglages factorisée** : trois phases
      l'avaient recopiée en entier pour ajouter une clé ; elle lit maintenant
      les bornes dans `editor`
- [x] 2026-11-07 — **312 tests pgTAP** (dont 30 nouveaux) et **57 parcours
      Playwright** + 3 du webhook au vert

### Phase 2a — contenu et jeu (fusionnée dans `main` le 2026-11-07, PR #2)

- [x] 2026-11-06 — **`/enfant/entrer` corrigé** : la destination vient
      d'`appUrl()` et non de `x-forwarded-host`, avec un test qui envoie un
      en-tête forgé depuis une session connectée
- [x] 2026-11-06 — **Huit réglages de la phase 2** dans `app_settings`, bornés
      et validés par trigger ; `app_setting_bool` et `app_setting_text` ajoutés
- [x] 2026-11-06 — **`themes`** : référentiel éditable, `texts.theme` migré en
      `theme_slug`, liste semée provisoire (ADR 0016)
- [x] 2026-11-06 — **`attempt_sessions` et `attempts`** : une ligne par réponse,
      aucune valeur calculée stockée, aucune écriture cliente, justesse tranchée
      en base, purge des réponses brutes (ADR 0015)
- [x] 2026-11-06 — **Lecteur d'exercice** : explication à la question réglée,
      essais suivant le réglage, aucun état gardé côté navigateur (ADR 0017)
- [x] 2026-11-06 — **Lecture thématique** : filtre par thème, confort de lecture
      enregistré par enfant, lecture à voix haute par la synthèse du terminal
- [x] 2026-11-06 — **Progression** : positive côté enfant, agrégée côté parent,
      avec la raison écrite à l'écran
- [x] 2026-11-06 — **162 tests pgTAP** (dont 30 nouveaux) et **36 parcours
      Playwright** au vert ; `pnpm verify` vert
- [x] 2026-11-06 — **20 captures d'écran** dans `docs/screens/phase-2a/`

### Phase 2b — motivation (fusionnée dans `main` le 2026-11-07, PR #3)

- [x] 2026-11-07 — **Règles de badge en JSONB validé** (`badge-rule.v1`), cinq
      badges livrés par migration, attribution par trigger après chaque
      tentative (ADR 0019)
- [x] 2026-11-07 — **Avatar** : catalogue `avatar_items`, rendu SVG tokenisé
      sans visage, déblocage par badge vérifié en base (ADR 0020)
- [x] 2026-11-07 — **Messages de l'avatar sans texte libre de l'enfant**, et
      carte d'aide permanente avec 119 / 3114 / 15 (ADR 0018)
- [x] 2026-11-07 — **Notifications** : boîte dans l'application, heures calmes
      évaluées dans le fuseau de la famille, plafond hebdomadaire (ADR 0021)
- [x] 2026-11-07 — **196 tests pgTAP** (dont 34 nouveaux) et **39 parcours
      Playwright** au vert ; `pnpm verify` vert
- [x] 2026-11-07 — **14 captures d'écran** dans `docs/screens/phase-2b/`

### Phase 2c — abonnement (fusionnée dans `main` le 2026-11-07, PR #4)

- [x] 2026-11-07 — **Droit d'accès calculé en base** : abonnement actif,
      période payée restante, ou essai gratuit depuis la création du compte.
      Vérifié dans `start_attempt_session` et `record_attempt`, pas seulement à
      l'écran (ADR 0022)
- [x] 2026-11-07 — **`subscriptions` et `stripe_events`** : aucune écriture
      cliente, webhook seul écrivain, rejeux neutralisés (ADR 0023)
- [x] 2026-11-07 — **Paiement Stripe en mode test** : session créée côté
      serveur, tarif retrouvé par `lookup_key`, clé `sk_live_` refusée
- [x] 2026-11-07 — **Paywall** côté enfant (exercices et lecture fermés,
      progression et badges intacts) et écran d'abonnement côté parent
- [x] 2026-11-07 — **212 tests pgTAP** (dont 16 nouveaux) et **41 parcours
      Playwright** au vert ; `pnpm verify` vert
- [x] 2026-11-07 — **6 captures d'écran** dans `docs/screens/phase-2c/`
- [x] 2026-11-07 — **Audit de la phase 2 traité** (7 points) : le webhook ne
      marque plus un événement traité avant que l'écriture ait réussi et rend
      500 pour que Stripe rejoue ; l'état de l'abonnement est relu chez Stripe
      au lieu d'être cru sur parole (l'ordre de livraison n'est pas garanti) ;
      l'entretien est programmé par `pg_cron` ; la bonne réponse d'un exercice
      n'est plus lisible par un client ; `has_active_access` redevient interne ;
      les séries de jours se comptent dans le fuseau de la famille —
      **223 tests pgTAP** et **44 parcours Playwright** au vert

### Phase 1 — comptes familles (2026-11-06)

- [x] 2026-11-06 — **Audit de la PR traité** (5 points) : l'entrée en mode
      enfant referme l'espace parent (un enfant pouvait sinon y entrer sans
      code pendant trente minutes), une seule fonction valide toutes les
      destinations de redirection (`/\evil.com` passait), l'âge de la connexion
      ne lit plus `iat` (réécrit à chaque rafraîchissement) et accepte `oauth`,
      date de consentement et fraîcheur de connexion sur l'horloge réelle
      (exception écrite dans l'ADR 0005), secret de cookies dédié obligatoire
      en production — **132 tests pgTAP** et **33 tests Playwright** au vert

- [x] 2026-11-06 — **Numérotation des phases corrigée** : `TACHES.md`,
      `docs/plan-tables-restantes.md`, brief enregistré dans
      `docs/brief-phase-1.md` ; documents d'Aïda déplacés dans `docs/sources/`
- [x] 2026-11-06 — **Base** : `app_settings` (limite d'enfants réglable),
      `legal_documents` (CGU et confidentialité versionnées, première version
      publiée par migration), `record_consent`, `consent_is_current`,
      `account_state`, triggers OL002/OL003/OL006/OL007,
      `auth_login_age_seconds`, `require_fresh_login`, `reset_parent_pin`,
      `parent_pin_state`, `delete_account` durci (connexion récente exigée)
- [x] 2026-11-06 — **Données de référence sorties du seed** : langues, niveaux
      et matières passent en migration — une base distante montée sans seed
      n'acceptait ni texte d'interface ni profil enfant
- [x] 2026-11-06 — **Textes d'interface en migration** (≈ 170 clés, fr + en),
      codes d'erreur OL001→OL007 traduits ; `fallback.fr.json` régénéré
- [x] 2026-11-06 — **Web** : accueil public, inscription, connexion,
      confirmation d'adresse, mot de passe oublié, consentement, création du
      code parental, premier enfant, « qui joue ? », mode enfant, verrou,
      espace parent, profils enfants (liste, ajout, modification, suppression),
      réglages, changement et réinitialisation du code, suppression du compte,
      page introuvable — tous les textes venant de `ui_strings`
- [x] 2026-11-06 — **Protection des routes** : `proxy.ts` (Next 16), contrôle
      optimiste ; la RLS et les triggers restent la vraie barrière
- [x] 2026-11-06 — **127 tests pgTAP au vert** (dont 40 nouveaux : consentement,
      limite d'enfants, réglages, connexion récente, verrou du code)
- [x] 2026-11-06 — **5 parcours Playwright au vert** : inscription → consentement
      → enfant, verrouillage et réinitialisation du code, cloisonnement entre
      deux familles, suppression de compte ; nouveau job CI `e2e`
- [x] 2026-11-06 — **48 captures d'écran** (375 px et 1280 px) dans
      `docs/screens/phase-1/`
- [x] 2026-11-06 — **ADR 0010 à 0014** : consentement versionné, réinitialisation
      du code, enfant actif, absence de bandeau cookies, limite d'enfants
- [x] 2026-11-06 — Mot de passe minimum porté à **10 caractères**, confirmation
      d'adresse **obligatoire**, changement de mot de passe exigeant une
      connexion récente (`supabase/config.toml`)

### Phase 0 — fondations

- [x] 2026-11-05 — Lecture des documents produit, rédaction de `CLAUDE.md`,
      `docs/brief-phase-0.md` et `TACHES.md`
- [x] 2026-11-06 — **A. Monorepo** : pnpm workspaces + Turborepo, `apps/web`,
      `packages/{design-tokens,i18n,db,config}`, prettier, git initialisé
- [x] 2026-11-06 — **B. Design tokens** : `tokens.json` en 3 couches, générateurs
      CSS (Tailwind v4, palette par défaut supprimée) / TS / Swift / Kotlin,
      contrôle de contraste **30 paires AA conformes** en clair et sombre
- [x] 2026-11-06 — **C. i18n** : `locale`/`format`/`strings`/`load`, repli en
      cascade (langue → fr base → fr embarqué), `Intl`, RTL via `getDirection`
- [x] 2026-11-06 — **D. Schéma** : 13 tables, RLS deny par défaut, privilèges
      au niveau colonne, `app_now()`, `delete_account()`, triggers _(écrit, pas
      encore appliqué)_
- [x] 2026-11-06 — **E. Tests pgTAP** : 5 fichiers, 29 assertions dont les
      tentatives d'accès interdit _(écrit, pas encore exécuté)_
- [x] 2026-11-06 — **F. Auth** : trigger de création de parent, rôles staff,
      seed avec 4 comptes de démonstration _(écrit, pas encore appliqué)_
- [x] 2026-11-06 — **G. Page de preuve** : `/foundations` (et non `/_foundations` :
      un dossier préfixé `_` est privé dans l'App Router et n'est pas routé)
- [x] 2026-11-06 — **H. CI** : deux jobs GitHub Actions, barrières anti-dur,
      dérive des sorties générées, pgTAP
- [x] 2026-11-06 — **I. Docs** : README, `.env.example`, 7 ADR
- [x] 2026-11-06 — Chaîne locale verte : `pnpm verify` (tokens, contraste,
      barrières, format, lint, typecheck, build)
- [x] 2026-11-06 — Docker redémarré, base locale montée : 7 migrations + seed
      appliqués sans erreur
- [x] 2026-11-06 — **30 tests pgTAP au vert**, dont 3 corrections de tests faux
      (anonyme refusé par les privilèges et non par la RLS ; comptages pollués
      par le seed ; écriture RLS sans effet plutôt qu'en erreur)
- [x] 2026-11-06 — `database.types.ts` (408 lignes) et `fallback.fr.json`
      (21 textes) générés depuis la base
- [x] 2026-11-06 — **Page `/foundations` vérifiée** : heure décalée de 2 jours,
      famille A 2 enfants / famille B 1 enfant / lecture croisée 0 / anonyme 0,
      3 exercices publiés et 0 brouillon, repli français en page anglaise
- [x] 2026-11-06 — Barrières prouvées : couleur, `px` et texte en dur font
      échouer `pnpm guards` et `pnpm lint`
- [x] 2026-11-06 — Projet Supabase distant `over-learn` créé (Paris, eu-west-3,
      ref `rpqlcqtzoeqyaajoxlrz`) et dépôt privé `overlearn00/over-learn` poussé
- [x] 2026-11-06 — Correction : `.env.local` vit dans `apps/web/`, pas à la
      racine — Next.js lit les variables depuis le dossier de l'app
- [x] 2026-11-06 — **Audit de sécurité traité** : `EXECUTE` repris à `anon`
      (il pouvait appeler `delete_account`), privilèges par défaut coupés,
      `app_now` vérifie l'appelant, dernier administrateur protégé —
      **41 tests pgTAP** au vert
- [x] 2026-11-06 — CI : actions mises à jour (checkout v7, setup-node v7,
      pnpm v6, supabase v3), `@types/node` dans `packages/db`, clés lues
      depuis `supabase status -o env`
- [x] 2026-11-06 — Document de référence rétabli : le Pitch, **CP→Terminale**,
      les douze niveaux actifs
- [x] 2026-11-06 — **Contournement du verrou fermé** : `set_parent_pin` rend
      `ok` ou `wrong_current_pin` au lieu de lever une exception, qui annulait
      l'échec enregistré — **87 tests pgTAP**, preuve aussi par l'API REST
- [x] 2026-11-06 — **Code parental durci** : `pin_hash` n'est plus lisible
      (privilèges de colonne), changer le code exige le code actuel,
      cinq échecs verrouillent quinze minutes sur l'heure applicative,
      contrôle de dérive du schéma appliqué par la base — **79 tests pgTAP**
- [x] 2026-11-06 — **Point 4 de l'audit livré** : contenu d'exercice en
      `content` JSONB validé par schéma JSON versionné (`pg_jsonschema`,
      `packages/content-schema`), `schema_version`, `is_demo`, `publish_at`,
      statut `archived`, `content_revisions` et son trigger, avatar et
      préférences de lecture sur `children`, code parental haché sur `parents`,
      `delete_demo_content()` — **67 tests pgTAP**

## À faire — après la phase 3 (plan daté : docs/plan-tables-restantes.md)

- [ ] `tutor_leads` (phase 3) — avec l'espace tuteur
- [x] 2026-11-06 — **Décisions préalables tranchées** (par défaut, et toutes
      modifiables sans migration) : ce que mesure `attempts`, pas de texte libre
      de l'enfant vers l'avatar + carte d'aide permanente, thèmes en référentiel
      éditable, avatar en SVG géométrique tokenisé, règles de badge en JSONB,
      modèle Stripe. Tableau des défauts et de l'endroit où les changer :
      `docs/brief-phase-2.md`
- [ ] Reste à obtenir : la liste réelle des thèmes (Aïda) et le compte Stripe en
      mode test (Ibrahima). La liste des thèmes se change maintenant depuis
      l'administration, sans migration.
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [ ] **Pièces d'avatar** : l'écran les publie mais n'en crée pas. Ajouter une
      pièce demande une forme (`shape_key`) que le composant SVG sait dessiner,
      donc du code. À rouvrir si Aïda veut en ajouter seule.
- [x] 2026-11-07 — **Médias livrés en phase 3d** : seau privé, EXIF retiré,
      description obligatoire, sélecteur dans l'éditeur de textes.
- [x] 2026-12-10 — **L'export rend un vrai `.xlsx`** (PR #92, lot N1) :
      `apps/web/lib/xlsx.ts` écrit le classeur à la main, sans bibliothèque,
      parce qu'un CSV ne porte ni son séparateur, ni son encodage, ni le type
      de ses colonnes, et qu'Excel en français devine mal les trois (ADR 0082).
      **L'import reste en CSV**, et c'est voulu : relire des classeurs
      demanderait la bibliothèque que l'écriture a permis d'éviter. Le choix
      est dit à Aïda avant le clic — « le CSV est celui qui se réimporte ».
- [x] **Colonne « correct » à l'export** : laissée vide, parce que
      `correct_choice_id` n'est pas lisible dans la table depuis l'audit de la
      phase 2. La remplir demande un appel de fonction par ligne.
      — vérifié le 2026-12-10 : `apps/web/app/admin/export/[kind]/route.ts:111`
      appelle `staff_exercise_answers()` une fois pour tout le fichier et écrit le
      rang en l. 130 ; la fonction vient de
      `supabase/migrations/20261111141200_import_by_stable_key.sql`.
- [x] 2026-11-07 — **Deuxième facteur de secours livré en phase 4** : deux clés
      TOTP par compte, et `docs/recuperation-second-facteur.md` pour les trois
      cas de perte. Pas de code de récupération à usage unique — un secret à
      ranger dans un fichier et valable des mois ne vaut pas mieux qu'une
      seconde clé (ADR 0035).

## À faire — phase 4, finitions

- [ ] **Le cycle de vie de l'abonnement n'est PAS joué par le vrai Stripe**
      (scénario 4). Depuis l'ADR 0098, la CI le joue avec un faux Stripe qui garde
      un état ; reste le compte en mode test. Note d'origine : Le parcours vérifie les états et ce qu'ils ouvrent ou ferment —
      souscription, renouvellement, résiliation, expiration par l'heure
      simulée — mais les états sont posés avec la clé de service, pas par des
      événements Stripe. Raison : le webhook relit systématiquement
      l'abonnement chez Stripe avant d'écrire (c'est voulu, l'ordre de
      livraison n'est pas garanti), donc il ne se traverse pas sans compte
      Stripe. Deux issues : le compte en mode test (Ibrahima), ou
      `stripe-mock` dans la CI. Les trois parcours du webhook (signature
      absente, forgée, échec en cours de traitement) sont déjà couverts
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [ ] **Rien n'est déployé pour la session avec cinq familles.** Le brief
      demandait de ne rien mettre en ligne sans accord : `docs/test-familles.md`
      décrit les deux options (local, ou une préversion avec son propre projet
      Supabase) et le choix reste à faire
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [ ] **Aucune alerte quand un membre d'équipe n'a qu'une seule clé TOTP.**
      L'écran de sécurité le dit quand il y va ; rien ne le lui rappelle
- [ ] **L'export des exercices reste limité** : la colonne « correct » est vide
      (voir « après la phase 3 »), et l'import/export passe par du CSV et non
      par un vrai `.xlsx`
      — au 2026-12-10, il reste : le CSV. La colonne « correct » n'est plus vide
      (`apps/web/app/admin/export/[kind]/route.ts:130`).

## À faire — phase 2, finitions

- [ ] **Créer le compte Stripe en mode test** (Ibrahima), puis coller
      `STRIPE_SECRET_KEY` dans `apps/web/.env.local` et créer le tarif avec la
      clé `overlearn_famille_mensuel`
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [ ] **Vérifier le parcours de paiement de bout en bout** une fois le compte
      créé : `stripe listen --forward-to localhost:3000/api/stripe/webhook`, avec
      un compte Stripe (ou un bac à sable) réservé à la base locale, jamais celui
      d'une base en service (ADR 0098),
      paiement avec une carte de test, puis vérifier la ligne `subscriptions`
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [x] 2026-11-07 — **Test de positionnement jouable (phase 4)** : il s'ouvre
      depuis l'entraînement et sert les exercices `positioning` du niveau,
      toutes matières confondues. Il ne CHANGE PAS le niveau de l'enfant, et
      l'écran de fin le dit : la règle qui traduit un score en niveau suggéré
      est une décision pédagogique qui n'est pas prise. À trancher avec Aïda
      avant
      d'écrire l'écran — voir « Décisions à trancher »
- [x] `media` : repoussée tant qu'aucun écran n'affiche d'image. L'avatar est en
      SVG tokenisé, les exercices sont textuels
      — vérifié le 2026-12-10 : la table existe
      (`supabase/migrations/20261107150200_media.sql`) et un écran affiche bien
      une image — `apps/web/app/enfant/lire/[type]/[slug]/page.tsx`.
- [ ] Décider du modèle tarifaire définitif (prix, mensuel ou annuel, palier
      d'enfants) — aujourd'hui : par compte, palier à 2 enfants, mensuel
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [ ] **Portail client Stripe** : la résiliation se fait sur le site depuis
      l'ADR 0098 ; le portail reste à configurer pour la carte et les factures.
      Note d'origine : la résiliation passe par nous. La loi française impose une résiliation en ligne aussi
      simple que la souscription, et un abonné qui ne trouve pas comment
      partir fait une réclamation, pas un e-mail poli. Le portail Stripe le
      fournit en une page de configuration.
- [ ] **Un seul essai gratuit par foyer** avant l'ouverture : l'essai se compte
      aujourd'hui depuis la création du compte, donc une nouvelle adresse
      électronique rouvre sept jours, indéfiniment. À borner par empreinte de
      moyen de paiement côté Stripe (`trial_settings`), ou par adresse
      normalisée. Sans intérêt tant qu'il n'y a pas de clients ; coûteux dès
      qu'il y en a.

## À faire — phase 1, finitions

- [ ] Recoller dans `apps/web/.env.local` l'URL et la clé publiable du projet
      distant (les deux lignes commentées ont été perdues le 2026-11-06 en
      réécrivant le fichier ; elles se retrouvent dans le tableau de bord)
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [ ] Faire relire les textes CGU / confidentialité par un juriste avant toute
      mise en ligne (rédaction de travail, migration
      `20261106150600_legal_documents_first_version.sql`)
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [x] **Repli i18n à réparer** : quand la lecture de `ui_strings` échoue, l'app
      lève une exception et renvoie 500 au lieu de retomber sur
      `fallback.fr.json`. Constaté le 2026-11-06 sur le premier déploiement
      Vercel, base distante encore vide : « Lecture de ui_strings impossible :
      Could not find the table 'public.ui_strings' ». La cascade promise par
      `CLAUDE.md` (langue → fr base → fr embarqué) doit couvrir aussi la panne
      de base, sinon un hoquet de Supabase coupe le site entier.
      — vérifié le 2026-12-10 : `packages/i18n/src/load.ts:95` (`traceFailure`)
      retombe sur le repli embarqué pour une erreur de requête (l. 118) comme pour
      une exception (l. 125) ; prouvé dans les deux sens par
      `packages/i18n/src/load.test.ts` ; ADR 0079.
- [ ] Vérifier le parcours au lecteur d'écran (VoiceOver) et au clavier seul
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [ ] Définir `OVERLEARN_COOKIE_SECRET` sur l'environnement de production
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt

## À faire — mise en ligne

- [x] 2026-11-06 — **Projet Vercel `over-learn` créé** (équipe Over_Learn,
      compte `overlearn00@gmail.com`), relié à `overlearn00/over-learn`,
      racine `apps/web`, build `cd ../.. && pnpm turbo run build --filter=@over-learn/web`.
      Ce dépôt signe désormais ses commits avec `overlearn00@gmail.com` : un
      plan Hobby refuse de déployer un commit dont l'auteur n'est pas membre
      de l'équipe.

- [x] 2026-11-06 — **CLI Supabase reconnecté** sur le compte propriétaire
      (`overlearn00@gmail.com`, via GitHub) et dépôt relié au projet
      `rpqlcqtzoeqyaajoxlrz`
- [x] 2026-11-06 — **33 migrations appliquées sur Paris**, **sans le seed**
      (`supabase db push --remote` ; le CLI 3.0 vise la base locale par défaut,
      `--remote` est obligatoire)
- [x] 2026-11-06 — **Déploiement Vercel en ligne** : https://over-learn.vercel.app
      Accueil et inscription servis, textes venant de `ui_strings` sur la base
      distante
- [x] 2026-11-06 — **URL d'authentification du projet distant réglées** :
      `Site URL` sur `https://over-learn.vercel.app`, redirections autorisées
      `…/auth/callback` et `…/auth/callback**` (la seconde parce que l'app
      ajoute `?next=/chemin`, et qu'un `*` simple ne franchit pas les barres
      obliques)
- [ ] **Essayer une vraie inscription** avec une adresse réelle : vérifier que
      le courriel de confirmation arrive et que son lien ramène bien sur le
      site en ligne
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [ ] Prévoir un projet Supabase distinct pour les déploiements de preview :
      aujourd'hui les variables ne sont posées que sur Production, donc les
      previews de PR ne tournent pas
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [x] 2026-11-07 — **CI verte sur `main`** après chacune des trois fusions de
      la phase 2 (jobs `quality`, `database`, `e2e`)

### Design v1 — relecture d'Ibrahima (2026-11-08)

- [x] **Fraunces remise à sa place.** Les étiquettes de section (« Mes
      matières », « Reprendre une ressource », « Demandes de réservation »,
      « Mercredi : créneaux », « Types de cours proposés », « Matières ») et les
      titres de ressource passent en Lexend 500. Elles étaient des `h2`, et la
      règle de base met Fraunces sur tous les titres : la famille est désormais
      redéclarée par la classe. Fraunces ne reste que sur les titres de page, le
      titre de la carte d'exercice et du prochain cours, et le montant du mois
- [x] **Libellé court de matière** (`subjects.short_label`, traduisible,
      facultatif, repli sur le libellé complet) et écran `/admin/matieres` pour
      le régler. « Mathématiques » tient maintenant dans un bouton étroit sans
      césure
- [x] **Écran de lecture repris** : le panneau « Confort de lecture » part dans
      un écran à l'élève (`/enfant/reglages`), le texte occupe la hauteur
      disponible, l'aide de l'avatar reprend la carte teintée de l'accueil, plus
      de barre d'onglets (la sortie est « Retour »), et tourner la page se fait
      par deux chevrons discrets à côté du compteur — plus de rangée de boutons
      sous le texte
- [x] **Accueil du professeur capturé en page entière** : la carte
      « Remplacement urgent » tombe sous la ligne de flottaison, et la maquette
      la montre
- [x] **Disponibilités** : les trois matières en grille de largeurs égales, et
      « Enregistrer mes disponibilités » collé au bas de l'écran (`sticky`,
      zone sûre respectée)
- [x] **`daily_exercise` prend le jour dans le fuseau de la famille**, comme
      `child_streak`. Il le prenait dans celui du serveur : passé minuit UTC —
      une heure du matin en France — l'exercice du jour changeait alors que la
      journée de l'enfant n'était pas finie

## À faire — espace professeur (V2)

**Rien de ce qui suit n'est commencé, et rien ne doit l'être sans l'accord
d'Ibrahima.** La design v1 n'a livré que des FORMES : deux maquettes assemblées
avec les composants partagés, sur une page de chantier fermée par défaut.

- [ ] **Confirmer les montants perçus par un professeur.** Aujourd'hui 15 €/h
      en individuel et 21 €/h pour un collectif à deux élèves, affichés sur la
      maquette. Ce sont des **décisions d'affaires non confirmées**, posées en
      réglages (`tutor_rate_individual_cents`, `tutor_rate_group2_cents`) pour
      qu'elles ne soient jamais à chercher dans le code.
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [ ] **Modèle de données du tutorat** : professeur, disponibilités, créneau,
      réservation, cours donné, versement. Rien n'existe en base.
- [ ] **Réservation** : qui réserve, qui annule, sous quel délai, et ce qui
      arrive à un cours non honoré.
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [ ] **Visioconférence** : quel fournisseur, et ce qu'il voit des mineurs.
      Point RGPD à part entière.
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [ ] **Stripe Connect** : versements aux professeurs, statut (auto-entrepreneur
      ou autre), facturation, seuils.
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [ ] **Vérification des profils** : diplômes, casier judiciaire (bulletin
      n° 3), et ce qu'on fait d'un refus.
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [ ] **Le rôle `tutor` existe déjà** dans `staff_role` depuis la phase 0, sans
      aucun droit associé. C'est par là que cela commencera.

## À faire — design v1, suites

- [ ] **Définition d'un mot touché** : les maquettes la promettent, elle n'est
      pas faite. Le réglage `reading_word_definitions_enabled` est **fermé**,
      et l'écran n'affiche la promesse que s'il est ouvert — plutôt qu'un
      bouton qui ne fait rien. **Décision d'Aïda** : d'où viennent les
      définitions (dictionnaire sous licence, rédaction interne, API tierce) ;
      chacune a un coût et des conséquences RGPD différentes. Le jour où la
      source existe, ouvrir le réglage et brancher l'appel.
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [ ] **Questions rattachées à une leçon** : un texte peut porter des exercices
      de compréhension, une leçon non. L'écran de lecture d'une leçon n'affiche
      donc pas « Passer aux questions ». À décider avec Aïda : une leçon se
      termine-t-elle par des questions, et sont-elles du même type ?
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [ ] **Logotype définitif, baseline et taille minimale** : la charte les
      laisse ouverts (« à définir après la maquette finale du logo »). Le
      logotype actuel est le wordmark Fraunces avec l'apostrophe corail, dans
      ses trois variantes de fond.
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [ ] **Palette à revoir après les tests avec de vrais élèves** : la charte le
      dit elle-même (« document de travail — palette et typographie sujettes à
      ajustement »). Tout se change dans `tokens.json`, et nulle part ailleurs.
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [ ] **Avatar dessiné par un illustrateur** : l'avatar actuel est provisoire
      (formes rondes, contours doux, sans visage). Les dessins se brancheront
      sur les mêmes clés de forme — un changement de données, pas de code.
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [ ] **Captures du guide d'Aïda** : `docs/guide-admin.md` renvoie aux captures
      de `docs/screens/design-v2/` plutôt que d'en embarquer. À reprendre si
      Aïda préfère des images dans le guide lui-même.
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt

## Décisions à trancher

- [x] ~~Niveaux du MVP~~ — **tranché le 2026-11-06 : CP→Terminale**, le Pitch
      fait référence. Les douze niveaux sont actifs dans le contenu de démo ;
      fermer un niveau reste une écriture sur `is_active`, sans migration.
- [ ] **Comment un score devient un niveau suggéré** (test de positionnement) :
      à partir de quel écart on propose le niveau inférieur ou supérieur, et
      sur combien de matières. Décision pédagogique, à prendre avec Aïda ; le
      seuil de réussite est déjà réglable
      (`placement_mastery_threshold_pct`, 70 % par défaut).
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [ ] Compréhension écrite en anglais dès le MVP ou plus tard ?
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [ ] Tuteurs repoussés après la phase 100 % exercices ?
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [x] ~~Technique de lecture à voix haute~~ — **tranché le 2026-11-06** :
      synthèse vocale du terminal (Web Speech API sur le web, TTS natif sur
      iOS et Android). Aucun fichier audio, aucun envoi à un tiers.
- [ ] Nom et dépôt de marque
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [ ] Parrainage / tirage au sort : MVP ou V2 ?
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt
- [x] Région Supabase : Francfort ou Paris
      — vérifié le 2026-12-10 : Paris (`eu-west-3`), écrit dans
      `docs/environnements.md:13` et 276.
- [ ] Police `Atkinson Hyperlegible` (libre, pensée pour la basse vision) :
      à valider avec l'orthophoniste, ou remplacer par une police dys dédiée
      — demande la base, un tiers ou Ibrahima : non vérifiable depuis le dépôt

## Idées

- Administration Android : le bouton qui relit une liste s'appelle « Réessayer »,
  même quand rien n'a échoué, et un réglage chiffré porte le libellé « Texte
  affiché ». Deux libellés à préciser (vu sur les captures du 2026-12-27).
- Android : des ronds et une case cochés restent au corail chez le parent,
  l'enfant et la démonstration. Le corail appartient au bouton qui fait avancer.

- **Un « mode nuit » choisi par l'enfant** plutôt que suivi du système. Les
  tokens portent déjà les deux modes et `data-theme` force l'un ou l'autre :
  il ne manque qu'un réglage et un bouton. À ne pas démarrer sans l'accord
  d'Ibrahima.
- **Lire à voix haute depuis la page en cours**, et non depuis le début de la
  ressource, quand l'élève revient sur une page déjà lue.
- **Un indicateur « déjà lu » dans la bibliothèque**, distinct de la barre
  d'avancement : aujourd'hui une ressource terminée affiche « Terminé », mais
  rien ne dit quand.
- **Phase F — les lectures de familles par l'équipe passent-elles seulement
  par des fonctions journalisées ?** Fait : option A, ADR 0097 (audit de la
  PR 18, point 6). `parents`, `children` et `consents`
  portent des politiques RLS de lecture pour `admin` et `support`. Elles
  contournent le chemin audité `find_family`, qui inscrit chaque consultation
  au journal et ne rend jamais le travail d'un enfant : un membre d'équipe peut
  lire ces tables par l'API REST sans laisser de trace. C'est aussi ce qui a
  rendu possibles les trois fuites corrigées dans la PR 18 (« Qui joue ? », le
  choix d'un profil, la progression par son adresse). À trancher : retirer ces
  trois politiques et faire passer toute lecture d'équipe par des fonctions
  `security definer` journalisées, ou les garder en documentant pourquoi
  `/admin/familles` en a besoin
- **Phase F — valider la syntaxe ICU quand un texte d'interface est
  enregistré** (audit de la PR 19 — à ne pas démarrer sans l'accord
  d'Ibrahima). Depuis la PR 19, un texte peut porter un pluriel
  (`{count, plural, one {…} other {…}}`). Une accolade oubliée ou une branche
  `other` manquante en administration et l'enfant verrait les accolades
  brutes à l'écran. L'enregistrement d'un `ui_string` doit refuser : des
  accolades déséquilibrées, un pluriel sans branche `other`, un sélecteur
  inconnu. La règle a sa place en base (trigger ou fonction d'écriture), pour
  qu'un import CSV ou un correctif direct soient tenus comme l'écran
