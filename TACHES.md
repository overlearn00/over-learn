# Over'Learn — Tâches

## Numérotation des phases (fixée le 2026-11-06)

0 = fondations · **1 = comptes familles sur le web** · 2 = apprentissage (avatar,
positionnement, exercices, textes, lecture dys, progression, badges,
notifications, Stripe en mode test) · 3 = administration · 4 = tests et
simulation · 5 = iOS · 7 = Android. Détail : `docs/brief-phase-1.md`.

## En cours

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
- [ ] **Régler le modèle de courriel d'invitation sur le projet distant**
      (Authentication → Email Templates → Invite user) : le lien doit porter
      `token_hash`, pas `{{ .ConfirmationURL }}` — sinon la session arrive dans
      le fragment de l'URL, que le serveur ne voit pas, et l'invitation tombe
      sur « ce lien n'est plus valable »
- [ ] **Créer le compte Brevo** (Ibrahima) puis brancher le SMTP dédié :
      sans lui, le serveur intégré de Supabase plafonne à quelques courriels par
      heure, donc trois invitations d'affilée suffisent à bloquer la quatrième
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
- [x] 2026-11-08 — **Premier administrateur nommé sur Paris** (Ibrahima) :
      connexion à `https://over-learn.vercel.app/admin` avec second facteur, et
      le contenu s'affiche. **Phase A terminée.** Reste à inviter Aïda en
      `editor` depuis `/admin/equipe`, ce qui demande d'abord le modèle de
      courriel `token_hash` sur le projet distant (voir plus haut)
- [ ] **Publier du contenu réel** : la base de recette ne porte pour l'instant
      que le contenu de démonstration (4 exercices, 2 textes, 1 leçon). Le vrai
      contenu est le travail d'Aïda, depuis `/admin`
- [ ] **Classer les codes de récupération Vercel** dans un gestionnaire de mots
      de passe, puis supprimer
      `~/ClaudeScratch/over-learn/2026-11-08/vercel-recovery-codes-*.txt`
      (sorti de la racine du dépôt le 2026-11-08, jamais suivi par git)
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
- [ ] **À trancher par Ibrahima — les lectures de familles par l'équipe**
      (`docs/decision-lectures-familles.md`, point 6 de l'audit de la PR 18,
      inscrit à la phase F par le brief). **Rien n'a été changé** : la décision
      touche la RLS de `parents`, `children` et `consents`, qui portent des
      données de mineurs. Aujourd'hui un membre d'équipe peut lire ces tables
      par l'API REST **sans laisser de trace**, alors que le chemin audité
      (`find_family`) journalise chaque consultation — le journal peut donc
      répondre faux à « qui a regardé ce dossier ». Deux options écrites avec
      leurs conséquences ; recommandation : retirer les trois politiques et
      passer par des fonctions journalisées, dans une PR à elle seule
- [ ] **À trancher par Ibrahima : deux essais gratuits qui peuvent
      s'additionner.** L'essai Stripe d'une formule (`plans.trial_days`, appliqué
      à l'abonnement payant) et l'essai gratuit du produit (réglage
      `subscription_trial_days`, compté par `access_state` avant tout paiement)
      sont deux mécanismes distincts : une famille peut avoir sept jours d'essai
      gratuit, s'abonner, puis recevoir encore l'essai Stripe de la formule. Il
      faut en garder un seul — ou décider explicitement qu'ils se cumulent — et
      que le site l'annonce de la même façon
- [x] 2026-11-10 — **`supabase/migrations/20261110170000_plans_and_pricing.sql`
      mis à la corbeille** (fichier non suivi laissé par une autre session,
      branche `feat/formules-et-tarifs` sans commit) : la PR 21 le remplace, il
      invente des prix (15 € et 20 €), et il crée la même table — les deux
      migrations ne pouvaient pas coexister
- [ ] **Créer le compte Stripe en mode test** (Ibrahima) : seul parcours qui
      n'est pas vérifié de bout en bout — voir « phase 2, finitions »
- [x] 2026-11-11 — **Recette manuelle de bout en bout sur la Recette en ligne**
      (`docs/recette-manuelle-2026-11-11.md`, brief recopié dans
      `docs/brief-recette-manuelle.md`). 62 vérifications, 19 anomalies :
      1 bloquant, 11 gênants, 7 cosmétiques. Les douze enregistrements `[QA]`
      créés ont été archivés, sauf deux que l'administration ne sait pas retirer
- [ ] **Corriger le bloquant de la recette : un exercice refusé par la base
      arrête la série d'un enfant.** Quand la validation d'une réponse échoue
      (`OL012`), l'écran dit « Cet exercice n'est pas disponible. » et ne
      propose que « Terminer », qui abandonne toute la série. Il faut sauter la
      question et continuer. Chemin atteignable par une vraie famille dès qu'un
      exercice est dépublié ou archivé pendant qu'un enfant y répond
- [ ] **Corriger la fuite de brouillons en mode enfant pour l'équipe.**
      `listExercises` (`apps/web/lib/content.ts`) ne filtre pas sur `status` et
      s'en remet à la RLS ; or `exercises_write_staff` est déclarée `for all`,
      donc un `admin` ou un `editor` lit tous les exercices, y compris depuis
      les écrans de l'enfant. Les écrans clients doivent filtrer eux-mêmes
- [ ] **Corriger la limite d'enfants annoncée mais non appliquée.** Le site et
      la page d'abonnement disent « Jusqu'à 2 enfants par compte » ; un
      troisième profil se crée sans résistance. L'écran affiche
      `access.tier_child_count ?? 2`, la base applique
      `app_settings.max_children_per_account`, qui vaut 6. Soit la limite est
      tenue, soit la phrase dit le vrai nombre — mais pas deux nombres
- [ ] **Rendre l'onboarding d'une famille neuve rejouable.** Un compte créé
      depuis `/admin/simulation` naît avec son consentement et son code déjà
      posés, et les inscriptions publiques sont fermées : le consentement
      horodaté, la version des CGU acceptée et la création du code parental ne
      sont vérifiables par aucun chemin sur la Recette
- [ ] **Les autres corrections de la recette** : formulaire de contenu vidé
      à chaque refus, écran de modification sans type / matière / niveau / texte
      rattaché, aller-retour export → réimport impossible pour les trois types,
      `/admin/export/lesson` qui sert les exercices, leçon importable tronquée,
      journal sans les créations ni les restaurations, `publish_at` non exposé,
      historique sans heure ni auteur, mauvaise réponse invisible dans « Mes
      progrès ». Détail et gravité dans le rapport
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
- [ ] **Pièces d'avatar** : l'écran les publie mais n'en crée pas. Ajouter une
      pièce demande une forme (`shape_key`) que le composant SVG sait dessiner,
      donc du code. À rouvrir si Aïda veut en ajouter seule.
- [x] 2026-11-07 — **Médias livrés en phase 3d** : seau privé, EXIF retiré,
      description obligatoire, sélecteur dans l'éditeur de textes.
- [ ] **Vraies images Excel (.xlsx)** : l'import et l'export passent par du
      CSV, qu'Excel ouvre et enregistre. Un vrai fichier `.xlsx` demanderait
      une bibliothèque de lecture de classeurs ; à faire seulement si Aïda
      trouve le CSV pénible à l'usage.
- [ ] **Colonne « correct » à l'export** : laissée vide, parce que
      `correct_choice_id` n'est pas lisible dans la table depuis l'audit de la
      phase 2. La remplir demande un appel de fonction par ligne.
- [x] 2026-11-07 — **Deuxième facteur de secours livré en phase 4** : deux clés
      TOTP par compte, et `docs/recuperation-second-facteur.md` pour les trois
      cas de perte. Pas de code de récupération à usage unique — un secret à
      ranger dans un fichier et valable des mois ne vaut pas mieux qu'une
      seconde clé (ADR 0035).

## À faire — phase 4, finitions

- [ ] **Le cycle de vie de l'abonnement n'est PAS joué par Stripe** (scénario
      4). Le parcours vérifie les états et ce qu'ils ouvrent ou ferment —
      souscription, renouvellement, résiliation, expiration par l'heure
      simulée — mais les états sont posés avec la clé de service, pas par des
      événements Stripe. Raison : le webhook relit systématiquement
      l'abonnement chez Stripe avant d'écrire (c'est voulu, l'ordre de
      livraison n'est pas garanti), donc il ne se traverse pas sans compte
      Stripe. Deux issues : le compte en mode test (Ibrahima), ou
      `stripe-mock` dans la CI. Les trois parcours du webhook (signature
      absente, forgée, échec en cours de traitement) sont déjà couverts
- [ ] **Rien n'est déployé pour la session avec cinq familles.** Le brief
      demandait de ne rien mettre en ligne sans accord : `docs/test-familles.md`
      décrit les deux options (local, ou une préversion avec son propre projet
      Supabase) et le choix reste à faire
- [ ] **Aucune alerte quand un membre d'équipe n'a qu'une seule clé TOTP.**
      L'écran de sécurité le dit quand il y va ; rien ne le lui rappelle
- [ ] **L'export des exercices reste limité** : la colonne « correct » est vide
      (voir « après la phase 3 »), et l'import/export passe par du CSV et non
      par un vrai `.xlsx`

## À faire — phase 2, finitions

- [ ] **Créer le compte Stripe en mode test** (Ibrahima), puis coller
      `STRIPE_SECRET_KEY` dans `apps/web/.env.local` et créer le tarif avec la
      clé `overlearn_famille_mensuel`
- [ ] **Vérifier le parcours de paiement de bout en bout** une fois le compte
      créé : `stripe listen --forward-to localhost:3000/api/stripe/webhook`,
      paiement avec une carte de test, puis vérifier la ligne `subscriptions`
- [x] 2026-11-07 — **Test de positionnement jouable (phase 4)** : il s'ouvre
      depuis l'entraînement et sert les exercices `positioning` du niveau,
      toutes matières confondues. Il ne CHANGE PAS le niveau de l'enfant, et
      l'écran de fin le dit : la règle qui traduit un score en niveau suggéré
      est une décision pédagogique qui n'est pas prise. À trancher avec Aïda
      avant
      d'écrire l'écran — voir « Décisions à trancher »
- [ ] `media` : repoussée tant qu'aucun écran n'affiche d'image. L'avatar est en
      SVG tokenisé, les exercices sont textuels
- [ ] Décider du modèle tarifaire définitif (prix, mensuel ou annuel, palier
      d'enfants) — aujourd'hui : par compte, palier à 2 enfants, mensuel
- [ ] **Portail client Stripe** avant l'ouverture : aujourd'hui, la résiliation
      passe par nous. La loi française impose une résiliation en ligne aussi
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
- [ ] Faire relire les textes CGU / confidentialité par un juriste avant toute
      mise en ligne (rédaction de travail, migration
      `20261106150600_legal_documents_first_version.sql`)
- [ ] **Repli i18n à réparer** : quand la lecture de `ui_strings` échoue, l'app
      lève une exception et renvoie 500 au lieu de retomber sur
      `fallback.fr.json`. Constaté le 2026-11-06 sur le premier déploiement
      Vercel, base distante encore vide : « Lecture de ui_strings impossible :
      Could not find the table 'public.ui_strings' ». La cascade promise par
      `CLAUDE.md` (langue → fr base → fr embarqué) doit couvrir aussi la panne
      de base, sinon un hoquet de Supabase coupe le site entier.
- [ ] Vérifier le parcours au lecteur d'écran (VoiceOver) et au clavier seul
- [ ] Définir `OVERLEARN_COOKIE_SECRET` sur l'environnement de production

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
- [ ] Prévoir un projet Supabase distinct pour les déploiements de preview :
      aujourd'hui les variables ne sont posées que sur Production, donc les
      previews de PR ne tournent pas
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
- [ ] **Modèle de données du tutorat** : professeur, disponibilités, créneau,
      réservation, cours donné, versement. Rien n'existe en base.
- [ ] **Réservation** : qui réserve, qui annule, sous quel délai, et ce qui
      arrive à un cours non honoré.
- [ ] **Visioconférence** : quel fournisseur, et ce qu'il voit des mineurs.
      Point RGPD à part entière.
- [ ] **Stripe Connect** : versements aux professeurs, statut (auto-entrepreneur
      ou autre), facturation, seuils.
- [ ] **Vérification des profils** : diplômes, casier judiciaire (bulletin
      n° 3), et ce qu'on fait d'un refus.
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
- [ ] **Questions rattachées à une leçon** : un texte peut porter des exercices
      de compréhension, une leçon non. L'écran de lecture d'une leçon n'affiche
      donc pas « Passer aux questions ». À décider avec Aïda : une leçon se
      termine-t-elle par des questions, et sont-elles du même type ?
- [ ] **Logotype définitif, baseline et taille minimale** : la charte les
      laisse ouverts (« à définir après la maquette finale du logo »). Le
      logotype actuel est le wordmark Fraunces avec l'apostrophe corail, dans
      ses trois variantes de fond.
- [ ] **Palette à revoir après les tests avec de vrais élèves** : la charte le
      dit elle-même (« document de travail — palette et typographie sujettes à
      ajustement »). Tout se change dans `tokens.json`, et nulle part ailleurs.
- [ ] **Avatar dessiné par un illustrateur** : l'avatar actuel est provisoire
      (formes rondes, contours doux, sans visage). Les dessins se brancheront
      sur les mêmes clés de forme — un changement de données, pas de code.
- [ ] **Captures du guide d'Aïda** : `docs/guide-admin.md` renvoie aux captures
      de `docs/screens/design-v2/` plutôt que d'en embarquer. À reprendre si
      Aïda préfère des images dans le guide lui-même.

## Décisions à trancher

- [x] ~~Niveaux du MVP~~ — **tranché le 2026-11-06 : CP→Terminale**, le Pitch
      fait référence. Les douze niveaux sont actifs dans le contenu de démo ;
      fermer un niveau reste une écriture sur `is_active`, sans migration.
- [ ] **Comment un score devient un niveau suggéré** (test de positionnement) :
      à partir de quel écart on propose le niveau inférieur ou supérieur, et
      sur combien de matières. Décision pédagogique, à prendre avec Aïda ; le
      seuil de réussite est déjà réglable
      (`placement_mastery_threshold_pct`, 70 % par défaut).
- [ ] Compréhension écrite en anglais dès le MVP ou plus tard ?
- [ ] Tuteurs repoussés après la phase 100 % exercices ?
- [x] ~~Technique de lecture à voix haute~~ — **tranché le 2026-11-06** :
      synthèse vocale du terminal (Web Speech API sur le web, TTS natif sur
      iOS et Android). Aucun fichier audio, aucun envoi à un tiers.
- [ ] Nom et dépôt de marque
- [ ] Parrainage / tirage au sort : MVP ou V2 ?
- [ ] Région Supabase : Francfort ou Paris
- [ ] Police `Atkinson Hyperlegible` (libre, pensée pour la basse vision) :
      à valider avec l'orthophoniste, ou remplacer par une police dys dédiée

## Idées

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
  par des fonctions journalisées ?** (audit de la PR 18, point 6 — à ne pas
  démarrer sans l'accord d'Ibrahima). `parents`, `children` et `consents`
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
