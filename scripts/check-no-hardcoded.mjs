#!/usr/bin/env node
/**
 * BARRIÈRES « RIEN EN DUR ».
 *
 * ESLint couvre le TypeScript. Ce script couvre ce qu'ESLint ne lit pas : le
 * CSS, le SQL, et les fichiers de configuration. Il échoue avec la liste exacte
 * des lignes fautives.
 *
 * Pourquoi un script plutôt qu'une relecture : une règle qu'on doit se rappeler
 * de respecter est une règle déjà perdue. Celle-ci casse le build.
 */
import { readdirSync, readFileSync, statSync } from 'node:fs';
import { join, relative, sep } from 'node:path';

const ROOT = process.cwd();

const IGNORED_DIRS = new Set([
  'node_modules',
  '.next',
  '.turbo',
  '.git',
  'dist',
  'generated',
  'coverage',
  // Sorties de compilation Swift : `.build` contient les dépendances
  // récupérées par SwiftPM (supabase-swift et ses exemples, qui portent leurs
  // propres migrations SQL avec des now()). Les relire reviendrait à juger le
  // code d'un tiers avec nos règles, et la barrière échouerait sur un dossier
  // que personne n'édite et que git ignore.
  '.build',
  // `.claude/worktrees/` : les copies de travail des AUTRES branches. Les
  // relire revient à juger du code qui n'est pas dans la branche contrôlée —
  // la barrière échouait sur les tests SQL d'un lot déjà fusionné, et le
  // message accusait un fichier que `git diff` ne montre pas. La CI n'a pas
  // de worktree, donc le défaut ne se voyait QUE sur la machine d'Ibrahima,
  // là où la barrière doit justement servir avant de pousser.
  '.claude',
  '.swiftpm',
  'DerivedData',
  // Sorties de Gradle. `build/` porte les rapports HTML de JUnit, qui ont leur
  // propre feuille de style — avec des couleurs en dur, des `px` et des
  // `padding-left`. Les juger reviendrait à faire échouer la barrière sur le
  // style d'un outil, et seulement chez qui vient de lancer les tests : la CI,
  // elle, part d'une copie neuve et ne les verrait jamais. Aucun fichier
  // versionné ne vit sous `build/` ni sous `.gradle/`.
  'build',
  '.gradle',
]);

/** tokens.json EST la source des couleurs : c'est le seul endroit où un hex est légitime. */
const ALLOWED_PATHS = [
  'packages/design-tokens/tokens.json',
  'packages/design-tokens/scripts',
  'scripts/check-no-hardcoded.mjs',
  // La page d'assemblage des comparaisons « maquette / écran construit ». Ce
  // n'est pas de l'interface : c'est un gabarit jetable qui pose deux images
  // côte à côte pour produire un PNG de documentation. Ses dimensions sont
  // celles de la MAQUETTE d'Aïda (390 px), et les exprimer en tokens du produit
  // laisserait croire que ce cadre fait partie du produit.
  'apps/web/e2e-screens/screens-design-v1.spec.ts',
  // Un LIEN SYMBOLIQUE vers `packages/design-tokens/generated/Tokens.kt`
  // (ADR 0067). Le dossier `generated/` est déjà écarté par IGNORED_DIRS, mais
  // le parcours suit les liens : sans cette ligne, la barrière jugerait le
  // fichier de tokens LUI-MÊME — c'est-à-dire la source légitime de toutes les
  // couleurs — et échouerait sur six cents `Color(0x…)`.
  'apps/android/app/src/main/kotlin/fr/overlearn/app/tokens/Tokens.kt',
  // Le même fichier, côté Swift : `Tokens.swift` est GÉNÉRÉ depuis
  // `packages/design-tokens/tokens.json` (`pnpm tokens`). C'est la source
  // légitime de toutes les couleurs de l'application — la juger reviendrait à
  // interdire la palette elle-même. `check-ios-keys.mjs` l'écarte déjà pour la
  // même raison.
  'apps/ios/OverlearnKit/Sources/OverlearnKit/Tokens/Tokens.swift',
];

/** Le seul fichier où now() est légitime dans un calcul : la définition d'app_now. */
const NOW_ALLOWED_FILES = [
  'supabase/migrations/20261106090400_app_time.sql',
  // Fiche d'une ressource (lot H) : la fenêtre de publication y est posée pour
  // la même raison que dans publish_at_visibility, et c'est la MÊME règle, pas
  // une nouvelle. Une publication est GLOBALE : si elle suivait app_now, un
  // compte de test décalé lirait un texte qu'Aïda n'a pas encore publié — et
  // verrait son illustration. Le raisonnement est écrit dans le fichier.
  'supabase/migrations/20261209170000_resource_detail.sql',
  // Redéfinition d'app_now (contrôle de l'appelant) : même exception, et elle
  // doit rester explicite — chaque nouvelle définition se déclare ici.
  'supabase/migrations/20261106120100_app_now_caller_check.sql',
  // Publication programmée : volontairement sur l'horloge réelle et non sur
  // app_now, pour qu'un compte de test décalé ne découvre pas un contenu non
  // encore publié. Le raisonnement est écrit dans le fichier.
  'supabase/migrations/20261106130400_publish_at_visibility.sql',
  // Textes juridiques : même raisonnement que publish_at. Une publication de
  // CGU est GLOBALE ; si elle suivait app_now, un compte de test décalé lirait
  // un texte non encore publié et consentirait à une version inexistante.
  'supabase/migrations/20261106150100_legal_documents.sql',
  // Audit phase 1, point 4 : l'âge de la connexion et la date de consentement
  // se mesurent sur l'horloge RÉELLE. amr est horodaté par le serveur
  // d'authentification, et une date de consentement est opposable : les deux
  // sortent du domaine de app_now. Raisonnement complet dans l'ADR 0005.
  'supabase/migrations/20261106160000_login_age_real_clock.sql',
  'supabase/migrations/20261106150600_legal_documents_first_version.sql',
  'supabase/migrations/20261106090000_foundations_helpers.sql',
  // Tentatives (phase 2a). Trois now() et trois raisons, toutes écrites dans
  // le fichier :
  //   1. la porte de publication d'un exercice, qui suit la même règle que
  //      publish_at_visibility — une publication est GLOBALE, et un compte de
  //      test décalé ne doit pas répondre à un exercice non encore publié ;
  //   2. la clôture des séries abandonnées, entretien global passé sur
  //      l'horloge réelle. Conséquence connue : une série ouverte par un
  //      compte de test décalé n'est pas close par cette fonction ;
  //   3. la purge des réponses brutes, qui est une durée de conservation.
  //      Comme une date de consentement, elle est opposable et ne se décale
  //      pas (même raisonnement que l'ADR 0005).
  // Les dates POSÉES sur une tentative, elles, viennent toutes d'app_now.
  'supabase/migrations/20261106170200_attempts.sql',
  // La série lue par une fonction (PR G). UN SEUL now(), et c'est la porte de
  // publication des questions — même règle que publish_at_visibility et que le
  // point 1 de `attempts.sql` ci-dessus : une publication est GLOBALE, et un
  // compte de test décalé ne doit pas se faire poser une question non encore
  // publiée. Prendre app_now ici rendrait cette fonction `security definer`
  // plus permissive que la RLS qu'elle contourne. Aucun autre temps n'entre
  // dans ce fichier : la série, elle, est horodatée par app_now ailleurs.
  'supabase/migrations/20261209120000_practice_session_view.sql',
  // La même fonction, redéfinie pour que l'ordre des questions ne se tire plus
  // au sort (départage par `code` et non par un uuid). La porte de publication
  // est reprise telle quelle : elle n'a pas changé, et la raison ci-dessus non
  // plus.
  'supabase/migrations/20261209150000_practice_session_view_stable_order.sql',
  // Abonnement (phase 2c) : `record_attempt` est redéfinie ici pour y ajouter
  // le contrôle du droit d'accès, et reprend donc la porte de publication de
  // l'exercice — même raison qu'au-dessus, une publication est globale. Le
  // droit d'accès, lui, se calcule entièrement sur app_now.
  'supabase/migrations/20261107100000_subscriptions.sql',
  // Correction de la recette du 11 novembre 2026 (n° 1) : `record_attempt` est
  // redéfinie pour accepter qu'une question soit SAUTÉE sur un exercice
  // dépublié. Elle reprend la même porte de publication qu'au-dessus, donc le
  // même now() et la même raison — une publication est globale, et un compte
  // de test décalé ne doit pas répondre à un exercice non encore publié.
  'supabase/migrations/20261111140100_record_attempt_skip.sql',
  // Correction de la recette du 11 novembre 2026 (n° 13) : la liste « à
  // revoir » écarte les exercices qui ne sont plus publiés, avec la même porte
  // que partout ailleurs. Proposer de revoir une question retirée mènerait
  // dans l'impasse que le n° 1 vient de corriger.
  'supabase/migrations/20261111141000_child_to_review.sql',
  // Audit de la PR 26 (point 4) : `record_attempt` est redéfinie pour que les
  // sauts ne consomment plus d'essai. Elle reprend la même porte de
  // publication, donc le même now() et la même raison — une publication est
  // globale, et un compte de test décalé ne doit pas répondre à un exercice
  // non encore publié.
  'supabase/migrations/20261111141400_audit_hardening.sql',
  // Lot 2 du brief « le SQL avant le Swift » (S5) : `record_attempt` est
  // redéfinie pour sauter elle-même une question dépubliée
  // (`p_skip_if_unpublished`). Elle reprend la même porte de publication, donc
  // le même now() et la même raison — une publication est globale, et un compte
  // de test décalé ne doit pas répondre à un exercice non encore publié. Les
  // dates POSÉES sur la tentative viennent toujours d'app_now.
  'supabase/migrations/20261129110000_skip_unpublished_and_level_from_child.sql',
  // Textes légaux, phase 3b : `publish_legal_document` horodate avec
  // l'horloge RÉELLE. Une publication de CGU est GLOBALE et juridiquement
  // opposable ; si elle suivait app_now, un compte de test décalé lirait un
  // texte non encore publié et consentirait à une version inexistante. Même
  // raisonnement que l'ADR 0005 et que legal_documents.sql.
  'supabase/migrations/20261107130000_admin_strings_settings_legal.sql',
  // Journal d'audit, phase 3c : la purge compte des jours de CONSERVATION.
  // Comme la purge des réponses brutes, c'est une durée opposable qui ne se
  // décale pas pour un compte de test (ADR 0005).
  'supabase/migrations/20261107140000_staff_and_audit.sql',
  // Outils de simulation, phase 4 : deux now() et deux raisons.
  //   1. la date de consentement d'une famille de test est posée sur
  //      l'horloge RÉELLE, comme pour un vrai parent — un consentement est
  //      opposable et ne se décale pas (ADR 0005) ;
  //   2. `test_families()` rend l'heure réelle À CÔTÉ de l'heure simulée :
  //      c'est tout l'objet de l'écran de simulation, montrer l'écart.
  // Le décalage, lui, n'est jamais calculé ici : il passe par app_now.
  'supabase/migrations/20261107160000_simulation.sql',
  // Durcissement de la simulation, audit de la phase 4 : l'ÂGE d'un compte se
  // mesure sur l'horloge réelle, comme l'âge de la connexion (ADR 0005). Un
  // compte de test ne doit pas pouvoir rajeunir en décalant sa propre horloge
  // — ce serait exactement le contournement que la règle cherche à fermer.
  'supabase/migrations/20261107170000_simulation_hardening.sql',
  'supabase/seed.sql',
  // Design v1. Trois fichiers, UNE seule raison, la même que
  // publish_at_visibility.sql : la PORTE DE PUBLICATION se compare à l'horloge
  // RÉELLE. Une publication est GLOBALE ; si elle suivait app_now, un compte de
  // test décalé verrait une leçon, un texte ou un exercice que personne d'autre
  // ne voit encore — et son retour serait faux. Tout ce qui est POSÉ sur une
  // lecture (date de début, date de mise à jour, jour de l'exercice du jour,
  // série en cours) passe, lui, par app_now.
  'supabase/migrations/20261108090100_lessons.sql',
  'supabase/migrations/20261108090200_reading_progress.sql',
  'supabase/migrations/20261108090300_daily_exercise.sql',
  'supabase/migrations/20261108110100_daily_exercise_timezone.sql',
  // Revue de la phase D : `daily_exercise` est redéfinie pour dire aussi si une
  // série a été terminée aujourd'hui. Le corps reprend la PORTE DE PUBLICATION
  // de l'exercice, donc son now() — même raison que ci-dessus : une publication
  // est globale, et un compte de test décalé ne doit pas répondre à un exercice
  // que personne ne voit encore. Le jour, lui, vient toujours d'app_now.
  'supabase/migrations/20261110160100_daily_exercise_done_today.sql',
  // Règles tenues par la base (ADR 0096). Deux usages. L'ENTRÉE EN VIGUEUR d'un
  // texte légal, puis la PORTE DE PUBLICATION de l'exercice, reprise telle quelle
  // dans `record_attempt` : les deux sont globales, et un compte de test décalé
  // ne doit ni figer ni ouvrir quoi que ce soit pour les autres. Le jour et
  // l'heure d'une réponse viennent toujours d'app_now.
  'supabase/migrations/20261231120000_rules_held_by_the_database.sql',
  // Un abonnement par famille (ADR 0098). Aucune règle d'accès ici : ces now()
  // mesurent des durées TECHNIQUES entre deux machines — la validité du bail
  // qui réserve un parcours de paiement, la date d'un rejeu de résiliation, la
  // date d'une alerte. Un compte de test décalé d'un mois ne doit ni garder un
  // bail un mois, ni retarder une résiliation chez Stripe. Le droit d'accès,
  // lui, reste calculé sur app_now.
  'supabase/migrations/20270101100000_one_subscription_per_family.sql',
  // ADR 0099. Même raison : les dates de relecture chez Stripe, et la fenêtre de
  // publication. `has_active_access` compare à `app_now`.
  'supabase/migrations/20270101110000_access_follows_payment.sql',
  // Audit du lot 2. Les deux mêmes usages que les fonctions d'origine : la fenêtre de
  // publication, globale, et l'entretien des séries abandonnées. Le jour de la famille et
  // l'heure d'une réponse viennent toujours d'app_now.
  'supabase/migrations/20270103100200_series_rotation_and_activity.sql',
];

/**
 * Les tests pgTAP ont besoin de now() : c'est exactement leur travail de
 * comparer l'heure applicative à l'heure réelle, et de poser des fixtures.
 */
const NOW_ALLOWED_PREFIXES = ['supabase/tests/'];

/** Une règle ne doit pas se déclencher sur un commentaire qui la décrit. */
function isCommentLine(line) {
  const trimmed = line.trim();
  return (
    trimmed.startsWith('//') ||
    trimmed.startsWith('/*') ||
    trimmed.startsWith('*') ||
    trimmed.startsWith('--') ||
    trimmed.startsWith('#')
  );
}

const RULES = [
  {
    id: 'couleur-en-dur',
    extensions: ['.ts', '.tsx', '.css', '.js', '.mjs'],
    pattern: /#[0-9a-fA-F]{3,8}\b|\b(?:rgb|rgba|hsl|hsla)\(/,
    message: 'couleur écrite en dur — utiliser un token (var(--color-…))',
  },
  {
    id: 'taille-en-dur',
    extensions: ['.ts', '.tsx', '.css'],
    pattern: /\b\d+(?:\.\d+)?px\b/,
    message: "taille en px — utiliser un token d'espacement ou de typographie",
  },
  {
    id: 'propriete-physique',
    extensions: ['.ts', '.tsx', '.css'],
    pattern:
      /(?:^|[^-\w])(?:margin|padding|border|inset)-(?:left|right)\b|(?:^|[^-\w])(?:left|right)\s*:|\b(?:marginLeft|marginRight|paddingLeft|paddingRight|borderLeft|borderRight)\b|text-align\s*:\s*(?:left|right)\b/,
    message:
      'propriété physique (left/right) — utiliser la propriété logique (inline-start / inline-end), sinon la mise en page casse en RTL',
  },
  {
    id: 'now-hors-app-now',
    extensions: ['.sql'],
    pattern: /\bnow\s*\(\s*\)/,
    message:
      'now() dans du SQL — la logique métier doit appeler app_now(parent_id) pour rester simulable',
    skipLine: (line) => /default\s+now\s*\(\s*\)/i.test(line) || /^\s*--/.test(line),
    allowedFiles: NOW_ALLOWED_FILES,
  },
  {
    // RÈGLES DYS DE LA CHARTE, rendues non négociables.
    //
    // Les trois interdits viennent du « à éviter » de la charte graphique v2 :
    // un long passage en italique ou en capitales se lit mal, et un texte
    // justifié creuse des rivières blanches qui font perdre la ligne. Une
    // règle qu'on doit se rappeler de respecter est une règle déjà perdue :
    // celle-ci casse le build.
    //
    // `font-style: italic` reste possible pour une locution d'un mot, en
    // ajoutant le chemin à ALLOWED_PATHS avec la raison — mais plus jamais par
    // distraction.
    id: 'lisibilite-dys',
    extensions: ['.ts', '.tsx', '.css'],
    pattern:
      /text-align\s*:\s*justify|font-style\s*:\s*italic|fontStyle\s*:\s*'italic'|text-transform\s*:\s*uppercase|textTransform\s*:\s*'uppercase'/,
    message:
      'règle dys de la charte : ni texte justifié, ni italique, ni capitales (charte v2, « à éviter »)',
  },
  // ---------------------------------------------------------------------------
  // LES MÊMES RÈGLES, EN KOTLIN (ADR 0073).
  //
  // Les quatre règles ci-dessus ne déclaraient que `.ts`, `.tsx`, `.css` et
  // `.sql` : aucun fichier `.kt` n'était lu, et aucun `.swift` ne l'est encore.
  // Le trou a été relevé en écrivant l'ADR 0073 — une barrière qui ne regarde
  // pas le code d'un client ne protège pas ce client.
  //
  // Les motifs ne sont PAS les mêmes qu'en CSS, et c'est tout le sujet :
  // Compose n'écrit pas `#2e3457` mais `Color(0xFF2E3457)`, pas `16px` mais
  // `16.dp`. Une règle recopiée du CSS ne verrait rien.
  //
  // CE QUE CES RÈGLES NE VOIENT PAS, dit franchement : un texte d'interface
  // écrit en dur dans un `Text("Bonjour")`. Un motif qui attraperait toute
  // chaîne littérale se déclencherait aussi sur les clés de `ui_strings`, les
  // étiquettes de test et les noms de route, qui sont tous légitimes. Ce
  // contrôle-là est tenu par les tests Compose, qui lisent l'écran par
  // étiquette et par clé.
  {
    id: 'couleur-en-dur-kotlin',
    extensions: ['.kt'],
    pattern: /Color\(0x|Color\(\s*(?:red|green|blue)\s*=|#[0-9a-fA-F]{6}\b/,
    message:
      'couleur écrite en dur dans du Kotlin — lire un token sémantique (OverLearnTheme / LocalPalette)',
  },
  {
    id: 'taille-en-dur-kotlin',
    extensions: ['.kt'],
    pattern: /\b\d+(?:\.\d+)?\.(?:dp|sp)\b/,
    message:
      "taille écrite en dur (x.dp / x.sp) — lire un token d'espacement, de taille ou de typographie",
  },
  {
    id: 'lisibilite-dys-kotlin',
    extensions: ['.kt'],
    pattern: /FontStyle\.Italic|TextAlign\.Justify|textTransform|\.uppercase\(\)|\.toUpperCase\(/,
    message:
      'règle dys de la charte : ni texte justifié, ni italique, ni capitales (charte v2, « à éviter »)',
  },
  {
    id: 'propriete-physique-kotlin',
    extensions: ['.kt'],
    // `Alignment.Start` et `Alignment.End` sont LOGIQUES et donc bons : ils
    // suivent la direction d'écriture. Ce sont leurs variantes « absolute »
    // qui cassent en RTL, parce qu'elles disent la gauche et la droite de
    // l'écran quoi qu'il arrive.
    pattern:
      /absolutePadding|Alignment\.Absolute|AbsoluteAlignment|absoluteOffset|\bpaddingFrom\b.*(?:Left|Right)/,
    message:
      'propriété physique (gauche/droite absolue) — employer la version logique (start / end), sinon la mise en page casse en RTL (arabe)',
  },
  // ---------------------------------------------------------------------------
  // LES MÊMES RÈGLES, EN SWIFT (I6).
  //
  // Le commentaire ci-dessus disait « aucun `.swift` ne l'est encore » : c'est
  // réparé ici. iOS est le client le plus avancé, et il était le seul sans
  // barrière de charte — les tokens tenaient tout seuls, par discipline.
  //
  // Les motifs sont ceux de SwiftUI : `Color(red:…)` et `Color(.sRGB…)` pour
  // une couleur fabriquée, `.italic()` et `.textCase(.uppercase)` pour la
  // lisibilité, `.leading`/`.trailing` étant déjà LOGIQUES en SwiftUI, ce sont
  // `.leftMirrored`, `UIRectEdge.left` et consorts qui cassent en RTL.
  //
  // CE QU'ELLES NE VOIENT PAS : un texte d'interface en dur. Il est tenu par
  // `check-ios-keys.mjs`, qui part des SITES D'APPEL du traducteur — une
  // barrière de motif, elle, se déclencherait sur les clés de `ui_strings`.
  {
    id: 'couleur-en-dur-swift',
    extensions: ['.swift'],
    // Trois portes, et il a fallu les trois : une couleur FABRIQUÉE
    // (`Color(red:…)`, `Color(.sRGB…)`, `Color(hue:…)`, `UIColor(red:…)`), une
    // couleur NOMMÉE du système (`Color.white`, `.foregroundStyle(.red)`) et un
    // `#rrggbb` dans une chaîne. La première version de cette règle ne voyait
    // que la première porte : `.foregroundStyle(Color.white)` passait, alors
    // que « jamais de blanc pur » est une règle de la charte (lisibilité dys).
    // `Color("nom")` n'est pas visé : c'est un jeu du catalogue, et il n'y en a
    // pas dans ce projet.
    pattern:
      /Color\(\s*(?:red|white|hue)\s*:|Color\(\s*\.(?:sRGB|displayP3)|UIColor\(\s*(?:red|white|hue)\s*:|Color\.(?:red|orange|yellow|green|mint|teal|cyan|blue|indigo|purple|pink|brown|white|black|gray|primary|secondary|accentColor)\b|(?:foregroundStyle|foregroundColor|fill|background|tint|stroke|shadow)\(\s*\.(?:red|orange|yellow|green|mint|teal|cyan|blue|indigo|purple|pink|brown|white|black|gray|primary|secondary|accentColor)\b|#[0-9a-fA-F]{6}\b/,
    // Le fichier qui CONTRÔLE les tokens doit pouvoir nommer une couleur : son
    // travail est d'affirmer que le fond de page n'est pas du blanc pur, et
    // cette affirmation s'écrit `!= Color.white`. C'est le seul endroit où
    // nommer une couleur est le propos, et non une négligence.
    allowedFiles: ['apps/ios/OverlearnKit/Tests/OverlearnKitTests/TokensTests.swift'],
    message:
      'couleur écrite en dur dans du Swift — lire un token sémantique (OverLearnTheme.color)',
  },
  {
    id: 'taille-en-dur-swift',
    extensions: ['.swift'],
    // `.font(.system(size: 17))` et les polices nommées à la main.
    pattern: /\.system\(\s*size:\s*\d|Font\.custom\(|\.font\(\s*\.custom\(/,
    message:
      'taille ou police écrite en dur — lire un token de typographie (Font.overlearn…), qui porte aussi Dynamic Type',
  },
  {
    id: 'espacement-en-dur-swift',
    extensions: ['.swift'],
    /*
      LES NOMBRES DE DISPOSITION, ET CE QUE CETTE RÈGLE NE VISE PAS.

      Une marge, un rayon, un interstice et une épaisseur de trait sont des
      décisions de charte : ils vivent dans `OverLearnSpace` et
      `OverLearnComponent`, pas dans un écran. La règle les réclame dès qu'un
      NOMBRE est écrit à leur place.

      Trois exclusions, toutes mesurées sur le dépôt plutôt que supposées :

      1. `0` passe. Il n'exprime aucune valeur de charte mais une intention de
         gabarit — « que cette vue ne prenne pas de place », « que les lignes se
         touchent et que la seule gouttière soit l'interligne de la typographie ».
         Les cinq `0` du code applicatif sont de ce genre : une ancre de
         défilement invisible, le blanc d'un saut de paragraphe, la rangée de
         mots du lecteur, et deux colonnes de texte qui s'appuient sur leur
         propre interligne.
      2. Le nombre doit être un LITTÉRAL, pas un morceau de nom. Sans cela
         `OverLearnSpace.stack2xs` — le token lui-même — serait signalé onze
         fois, et la barrière serait abandonnée en une semaine.
      3. `trait(2)` et les coordonnées de `AvatarArt.swift` ne sont pas des
         marges : c'est la géométrie de l'avatar sur sa grille de 100 points
         (ADR 0051), partagée au point près avec le web et Android. Les écrire
         en tokens les éloignerait de `packages/avatar/shapes.json`, qui est
         leur source commune.

      Ce qu'elle NE VOIT PAS, dit ici pour que personne ne s'y fie : un nombre
      passé par une variable (`let marge = 12`), un `offset(x:y:)`, et tout
      calcul. Une barrière honnête sur ses limites vaut mieux qu'une barrière
      large qu'on finira par contourner.
    */
    pattern:
      /\.padding\(\s*(?:\.[a-zA-Z]+\s*,\s*)?(?:[1-9]\d*|0?\.\d*[1-9])|\.cornerRadius\(\s*(?:[1-9]\d*|0?\.\d*[1-9])|(?<![A-Za-z0-9_])(?:width|height|minWidth|maxWidth|minHeight|maxHeight|idealWidth|idealHeight|spacing|lineWidth|lineSpacing|cornerRadius)\s*:\s*(?:[1-9]\d*|0?\.\d*[1-9])(?![A-Za-z0-9_])/,
    allowedFiles: ['apps/ios/Overlearn/Child/AvatarArt.swift'],
    message:
      'espacement, rayon ou épaisseur écrit en dur — lire un token (OverLearnSpace…, OverLearnComponent…) ; `0` est permis, il ne dit aucune valeur de charte',
  },
  {
    id: 'lisibilite-dys-swift',
    extensions: ['.swift'],
    // `.uppercased(with: locale)` et `.localizedUppercase` comptent autant que
    // `.uppercased()` : la charte écarte les capitales, pas une écriture
    // particulière des capitales.
    pattern:
      /\.italic\b|\.fontWeight\(\s*\.black\s*\)|\.textCase\(\s*\.upper|\.uppercased\(|\.localizedUppercase\b|\.justified\b/,
    // Le test qui CONTRÔLE cette règle doit pouvoir mettre une étiquette en
    // capitales pour la comparer à elle-même : c'est ainsi qu'il repère un
    // libellé tout en majuscules. Interdire le contrôle au nom de la règle
    // contrôlée reviendrait à supprimer le contrôle.
    allowedFiles: ['apps/ios/OverlearnUITests/AccessibiliteUITests.swift'],
    message:
      'règle dys de la charte : ni texte justifié, ni italique, ni capitales (charte v2, « à éviter »)',
  },
  {
    id: 'propriete-physique-swift',
    extensions: ['.swift'],
    // `.leading` et `.trailing` suivent la direction d'écriture : ils sont
    // BONS. Ce sont les variantes absolues qui cassent en arabe.
    pattern:
      /Edge\.Set\(\s*\.(?:left|right)|\.padding\(\s*\.(?:left|right)\b|UIRectEdge\.(?:left|right)|\.leftMirrored|\.rightMirrored/,
    message:
      'propriété physique (gauche/droite) — employer la version logique (leading / trailing), sinon la mise en page casse en RTL (arabe)',
  },
  {
    id: 'cle-secrete-exposee',
    extensions: ['.ts', '.tsx'],
    pattern: /NEXT_PUBLIC_[A-Z_]*(?:SECRET|SERVICE_ROLE|PRIVATE)/,
    message: 'clé secrète préfixée NEXT_PUBLIC_ — elle finirait dans le bundle navigateur',
  },
];

function isIgnored(path) {
  const rel = relative(ROOT, path);
  if (rel.split(sep).some((part) => IGNORED_DIRS.has(part))) return true;
  return ALLOWED_PATHS.some((allowed) => rel === allowed || rel.startsWith(`${allowed}${sep}`));
}

function* walk(dir) {
  for (const entry of readdirSync(dir)) {
    const full = join(dir, entry);
    if (isIgnored(full)) continue;
    const stats = statSync(full);
    if (stats.isDirectory()) yield* walk(full);
    else yield full;
  }
}

/**
 * BARRIÈRE « VERSION DE MIGRATION EN DOUBLE ».
 *
 * Une version de migration est le nombre en tête du nom de fichier. Deux
 * fichiers qui la partagent font échouer `supabase db push`, donc `deploy.yml`,
 * et le message de Supabase ne dit pas lequel des deux est en trop.
 *
 * Le cas réel : plusieurs lots écrits le même jour dans des branches séparées,
 * chacun datant sa migration `…100000` sans voir celle du voisin.
 *
 * CE QUE CETTE BARRIÈRE VOIT, ET CE QU'ELLE NE VOIT PAS — à dire franchement :
 * elle ne lit que les fichiers de la branche sur laquelle elle tourne. Deux
 * branches qui portent chacune la même version séparément passent toutes les
 * deux. Elle se déclenche au PREMIER passage où les deux migrations sont
 * réunies, c'est-à-dire sur `main` après la première fusion — et `pnpm guards`
 * y tourne AVANT que `deploy.yml` ne fasse son `db push`. La collision est donc
 * attrapée avant le déploiement, jamais pendant. Ce n'est pas la détection la
 * plus précoce possible, c'est celle qui ne laisse pas passer le `push`.
 */
function migrationVersionCollisions() {
  const dir = join(ROOT, 'supabase', 'migrations');
  let entries;
  try {
    entries = readdirSync(dir).filter((n) => n.endsWith('.sql'));
  } catch {
    return [];
  }

  const byVersion = new Map();
  for (const name of entries.sort()) {
    const version = name.match(/^(\d+)/)?.[1];
    if (!version) continue;
    if (!byVersion.has(version)) byVersion.set(version, []);
    byVersion.get(version).push(name);
  }

  return [...byVersion.entries()]
    .filter(([, names]) => names.length > 1)
    .map(([version, names]) => ({ version, names }));
}

const failures = [];
let scanned = 0;

for (const file of walk(ROOT)) {
  const rel = relative(ROOT, file);
  const ext = file.slice(file.lastIndexOf('.'));
  const applicable = RULES.filter((rule) => {
    if (!rule.extensions.includes(ext)) return false;
    if ((rule.allowedFiles ?? []).includes(rel)) return false;
    if (rule.id === 'now-hors-app-now' && NOW_ALLOWED_PREFIXES.some((p) => rel.startsWith(p))) {
      return false;
    }
    return true;
  });
  if (applicable.length === 0) continue;

  scanned += 1;
  const lines = readFileSync(file, 'utf8').split('\n');
  lines.forEach((line, index) => {
    if (isCommentLine(line)) return;
    for (const rule of applicable) {
      if (rule.skipLine?.(line)) continue;
      if (rule.pattern.test(line)) {
        failures.push({
          file: rel,
          line: index + 1,
          rule: rule.id,
          message: rule.message,
          text: line.trim(),
        });
      }
    }
  });
}

const collisions = migrationVersionCollisions();

if (failures.length > 0) {
  console.error(`Barrières « rien en dur » : ${failures.length} violation(s).\n`);
  for (const f of failures) {
    console.error(`  ${f.file}:${f.line}  [${f.rule}]  ${f.message}`);
    console.error(`      ${f.text}`);
  }
  console.error('\nCes règles viennent de CLAUDE.md. Pour un cas légitime, ajouter le chemin');
  console.error(
    'à ALLOWED_PATHS dans scripts/check-no-hardcoded.mjs, avec la raison en commentaire.',
  );
}

if (collisions.length > 0) {
  console.error(
    `\nBarrière « version-de-migration-en-double » : ${collisions.length} version(s) partagée(s).\n`,
  );
  for (const { version, names } of collisions) {
    console.error(`  version ${version} portée par ${names.length} fichiers :`);
    for (const name of names) console.error(`      supabase/migrations/${name}`);
  }
  console.error(
    "\nUne version ne peut appartenir qu'à un fichier : « supabase db push » échoue\n" +
      'sur le doublon, et le déploiement avec lui. Renommer la migration la plus\n' +
      'récente avec un horodatage postérieur à toutes les autres. Un fichier jamais\n' +
      'appliqué peut être renommé ; un fichier déjà appliqué, jamais — il faut alors\n' +
      'une nouvelle migration.',
  );
}

if (failures.length > 0 || collisions.length > 0) process.exit(1);

console.log(
  `Barrières « rien en dur » : ${scanned} fichiers contrôlés, aucune violation.\n` +
    'Barrière « version-de-migration-en-double » : aucune version partagée.',
);
