-- ============================================================================
-- LES TEXTES DE LA PHASE F — administration complète.
--
-- Cinq familles de clés :
--   1. les intitulés des CINQ GROUPES de la colonne d'administration, laissés
--      de côté à la phase B faute de migration (la liste était séparée
--      visuellement, mais rien ne disait ce que chaque groupe rassemblait) ;
--   2. le TABLEAU DE BORD : tuiles de chiffres, grille de couverture matière ×
--      niveau, actions rapides, dernières actions ;
--   3. les EN-TÊTES DE TABLE, communs à tous les écrans de gestion. Un seul
--      jeu de clés : « Statut » ne se traduit pas deux fois selon l'écran ;
--   4. les deux écrans nouveaux — QUESTIONS FRÉQUENTES et CONTENU DU SITE ;
--   5. les quatre refus nouveaux de la base (OL061 à OL064).
--
-- Le ton suit la charte : on dit ce qui s'est passé et quoi faire, jamais
-- « erreur ». Les apostrophes sont droites, comme tout le corpus.
-- ============================================================================

insert into public.ui_strings (key, lang, value, context) values

-- ============================================== 1. groupes de la colonne
  ('admin.nav.group.overview', 'fr', 'Vue d''ensemble',
   'Groupe de la colonne d''administration : le tableau de bord'),
  ('admin.nav.group.overview', 'en', 'Overview',
   'Admin sidebar group: the dashboard'),

  ('admin.nav.group.content', 'fr', 'Contenu',
   'Groupe de la colonne d''administration : ce qu''on écrit pour les élèves'),
  ('admin.nav.group.content', 'en', 'Content',
   'Admin sidebar group: what is written for pupils'),

  ('admin.nav.group.site', 'fr', 'Site public',
   'Groupe de la colonne d''administration : ce que lit un visiteur'),
  ('admin.nav.group.site', 'en', 'Public site',
   'Admin sidebar group: what a visitor reads'),

  ('admin.nav.group.reference', 'fr', 'Référentiels',
   'Groupe de la colonne d''administration : matières, thèmes, textes, badges, avatar'),
  ('admin.nav.group.reference', 'en', 'Reference data',
   'Admin sidebar group: subjects, themes, interface texts, badges, avatar'),

  ('admin.nav.group.watch', 'fr', 'Suivi',
   'Groupe de la colonne d''administration : familles, journal, simulation'),
  ('admin.nav.group.watch', 'en', 'Monitoring',
   'Admin sidebar group: families, audit log, simulation'),

  ('admin.nav.group.system', 'fr', 'Système',
   'Groupe de la colonne d''administration : réglages, formules, mentions, équipe, sécurité'),
  ('admin.nav.group.system', 'en', 'System',
   'Admin sidebar group: settings, plans, legal, team, security'),

  ('admin.nav.faq', 'fr', 'Questions fréquentes',
   'Entrée de la colonne d''administration : la FAQ du site public'),
  ('admin.nav.faq', 'en', 'FAQ',
   'Admin sidebar entry: the public site FAQ'),

  ('admin.nav.site', 'fr', 'Contenu du site',
   'Entrée de la colonne d''administration : les textes et le visuel du site public'),
  ('admin.nav.site', 'en', 'Site content',
   'Admin sidebar entry: public site copy and hero visual'),

-- ============================================== 2. tableau de bord
  ('admin.home.kpi.published', 'fr', 'Publié',
   'Tuile du tableau de bord : exercices, textes et leçons en ligne'),
  ('admin.home.kpi.published', 'en', 'Published',
   'Dashboard tile: exercises, texts and lessons live'),

  ('admin.home.kpi.review', 'fr', 'En relecture',
   'Tuile du tableau de bord : ce qui attend une relecture'),
  ('admin.home.kpi.review', 'en', 'In review',
   'Dashboard tile: waiting for review'),

  ('admin.home.kpi.draft', 'fr', 'Brouillons',
   'Tuile du tableau de bord : ce qui est commencé et pas envoyé'),
  ('admin.home.kpi.draft', 'en', 'Drafts',
   'Dashboard tile: started, not sent for review'),

  ('admin.home.kpi.gaps', 'fr', 'Cases vides',
   'Tuile du tableau de bord : couples matière/niveau sans rien de publié'),
  ('admin.home.kpi.gaps', 'en', 'Empty cells',
   'Dashboard tile: subject/level pairs with nothing published'),

  ('admin.home.kpi.unavailable', 'fr', 'Non disponible',
   'Tuile du tableau de bord quand la base refuse le comptage. Jamais un zéro : un refus n''est pas un résultat'),
  ('admin.home.kpi.unavailable', 'en', 'Unavailable',
   'Dashboard tile when the database refuses the count. Never a zero'),

  ('admin.home.coverage.title', 'fr', 'Couverture par matière et par niveau',
   'Titre de la grille du tableau de bord'),
  ('admin.home.coverage.title', 'en', 'Coverage by subject and level',
   'Dashboard matrix heading'),

  ('admin.home.coverage.intro', 'fr',
   'Ce qui est publié, matière par matière et niveau par niveau. Une case vide est un élève qui ouvre son application et ne trouve rien.',
   'Introduction de la grille de couverture'),
  ('admin.home.coverage.intro', 'en',
   'What is published, subject by subject and level by level. An empty cell is a pupil who opens the app and finds nothing.',
   'Coverage matrix introduction'),

  ('admin.home.coverage.exercises', 'fr',
   '{count, plural, one {# exercice} other {# exercices}}',
   'Case de la grille : exercices publiés'),
  ('admin.home.coverage.exercises', 'en',
   '{count, plural, one {# exercise} other {# exercises}}',
   'Matrix cell: published exercises'),

  ('admin.home.coverage.resources', 'fr',
   '{count, plural, one {# lecture} other {# lectures}}',
   'Case de la grille : textes et leçons publiés, comptés ensemble'),
  ('admin.home.coverage.resources', 'en',
   '{count, plural, one {# reading} other {# readings}}',
   'Matrix cell: published texts and lessons, counted together'),

  ('admin.home.coverage.none', 'fr', 'Rien de publié',
   'Case de la grille sans aucun contenu publié'),
  ('admin.home.coverage.none', 'en', 'Nothing published',
   'Matrix cell with nothing published'),

  ('admin.home.coverage.waiting', 'fr',
   '{count, plural, one {# en préparation} other {# en préparation}}',
   'Case de la grille : brouillons et relectures, qui ne comptent pas comme publiés'),
  ('admin.home.coverage.waiting', 'en',
   '{count, plural, one {# in preparation} other {# in preparation}}',
   'Matrix cell: drafts and reviews, which do not count as published'),

  ('admin.home.coverage.gaps', 'fr',
   '{count, plural, =0 {Aucune case vide : chaque niveau de chaque matière a du contenu publié.} one {# case n''a rien de publié.} other {# cases n''ont rien de publié.}}',
   'Résumé sous la grille de couverture'),
  ('admin.home.coverage.gaps', 'en',
   '{count, plural, =0 {No empty cell: every level of every subject has published content.} one {# cell has nothing published.} other {# cells have nothing published.}}',
   'Summary under the coverage matrix'),

  ('admin.home.quick.title', 'fr', 'Commencer',
   'Titre du bloc d''actions rapides du tableau de bord'),
  ('admin.home.quick.title', 'en', 'Get started',
   'Dashboard quick actions heading'),

  ('admin.home.activity.title', 'fr', 'Dernières actions',
   'Titre du bloc d''activité récente du tableau de bord'),
  ('admin.home.activity.title', 'en', 'Latest actions',
   'Dashboard recent activity heading'),

  ('admin.home.activity.empty', 'fr', 'Rien encore. Les actions de l''équipe apparaîtront ici.',
   'Bloc d''activité récente, vide'),
  ('admin.home.activity.empty', 'en', 'Nothing yet. Team actions will appear here.',
   'Recent activity block, empty'),

  ('admin.home.activity.more', 'fr', 'Voir tout le journal',
   'Lien du bloc d''activité vers le journal complet'),
  ('admin.home.activity.more', 'en', 'See the full log',
   'Link from the activity block to the full audit log'),

-- ============================================== 3. en-têtes de table
  ('admin.table.title', 'fr', 'Titre', 'En-tête de colonne'),
  ('admin.table.title', 'en', 'Title', 'Column header'),
  ('admin.table.code', 'fr', 'Code', 'En-tête de colonne : identifiant stable'),
  ('admin.table.code', 'en', 'Code', 'Column header: stable identifier'),
  ('admin.table.type', 'fr', 'Type', 'En-tête de colonne'),
  ('admin.table.type', 'en', 'Type', 'Column header'),
  ('admin.table.status', 'fr', 'Statut', 'En-tête de colonne'),
  ('admin.table.status', 'en', 'Status', 'Column header'),
  ('admin.table.updated', 'fr', 'Modifié', 'En-tête de colonne : date de dernière modification'),
  ('admin.table.updated', 'en', 'Updated', 'Column header: last change'),
  ('admin.table.actions', 'fr', 'Actions', 'En-tête de la colonne des actions de ligne'),
  ('admin.table.actions', 'en', 'Actions', 'Row actions column header'),
  ('admin.table.order', 'fr', 'Ordre', 'En-tête de colonne : rang d''affichage'),
  ('admin.table.order', 'en', 'Order', 'Column header: display rank'),
  ('admin.table.role', 'fr', 'Rôle', 'En-tête de colonne'),
  ('admin.table.role', 'en', 'Role', 'Column header'),
  ('admin.table.since', 'fr', 'Depuis', 'En-tête de colonne : date d''entrée dans l''équipe'),
  ('admin.table.since', 'en', 'Since', 'Column header: joined the team'),
  ('admin.table.email', 'fr', 'Adresse', 'En-tête de colonne : adresse électronique'),
  ('admin.table.email', 'en', 'Email', 'Column header: email address'),
  ('admin.table.sections', 'fr', 'Sections', 'En-tête de colonne : nombre de sections d''une leçon'),
  ('admin.table.sections', 'en', 'Sections', 'Column header: lesson section count'),
  ('admin.table.image', 'fr', 'Image', 'En-tête de colonne : aperçu d''une image'),
  ('admin.table.image', 'en', 'Image', 'Column header: image preview'),
  ('admin.table.description', 'fr', 'Description', 'En-tête de colonne'),
  ('admin.table.description', 'en', 'Description', 'Column header'),
  ('admin.table.rule', 'fr', 'Condition', 'En-tête de colonne : condition d''obtention d''un badge'),
  ('admin.table.rule', 'en', 'Condition', 'Column header: how a badge is earned'),
  ('admin.table.category', 'fr', 'Catégorie', 'En-tête de colonne : catégorie d''une pièce d''avatar'),
  ('admin.table.category', 'en', 'Category', 'Column header: avatar item category'),
  ('admin.table.unlock', 'fr', 'Débloqué par', 'En-tête de colonne : badge qui débloque une pièce'),
  ('admin.table.unlock', 'en', 'Unlocked by', 'Column header: badge that unlocks an item'),
  ('admin.table.key', 'fr', 'Clé', 'En-tête de colonne : clé d''un texte d''interface'),
  ('admin.table.key', 'en', 'Key', 'Column header: interface text key'),
  ('admin.table.value', 'fr', 'Texte affiché', 'En-tête de colonne : valeur d''un texte d''interface'),
  ('admin.table.value', 'en', 'Displayed text', 'Column header: interface text value'),
  ('admin.table.when', 'fr', 'Quand', 'En-tête de colonne : horodatage d''une action du journal'),
  ('admin.table.when', 'en', 'When', 'Column header: audit entry time'),
  ('admin.table.who', 'fr', 'Qui', 'En-tête de colonne : auteur d''une action du journal'),
  ('admin.table.who', 'en', 'Who', 'Column header: audit entry author'),
  ('admin.table.what', 'fr', 'Action', 'En-tête de colonne : nature d''une action du journal'),
  ('admin.table.what', 'en', 'Action', 'Column header: audit entry action'),
  ('admin.table.detail', 'fr', 'Détail', 'En-tête de colonne : ce qui a changé'),
  ('admin.table.detail', 'en', 'Detail', 'Column header: what changed'),
  ('admin.table.question', 'fr', 'Question', 'En-tête de colonne : question fréquente'),
  ('admin.table.question', 'en', 'Question', 'Column header: FAQ question'),
  ('admin.table.answer', 'fr', 'Réponse', 'En-tête de colonne : réponse à une question fréquente'),
  ('admin.table.answer', 'en', 'Answer', 'Column header: FAQ answer'),
  ('admin.table.languages', 'fr', 'Langues', 'En-tête de colonne : langues dans lesquelles un contenu existe'),
  ('admin.table.languages', 'en', 'Languages', 'Column header: languages a content exists in'),

  ('admin.strings.icu', 'fr',
   'Un pluriel s''écrit dans le texte : {count, plural, one {# question} other {# questions}}. La syntaxe est vérifiée à l''enregistrement, et un texte fautif est refusé plutôt qu''affiché avec ses accolades.',
   'Aide affichée au-dessus des textes d''interface'),
  ('admin.strings.icu', 'en',
   'A plural is written inside the text: {count, plural, one {# question} other {# questions}}. The syntax is checked on save, and a faulty text is refused rather than shown with its braces.',
   'Hint shown above the interface texts'),

  ('admin.table.inactive', 'fr', 'Fermé',
   'Pastille d''une matière ou d''un thème qui n''est plus proposé'),
  ('admin.table.inactive', 'en', 'Closed',
   'Pill for a subject or theme no longer offered'),

  ('admin.table.rows', 'fr',
   '{count, plural, one {# ligne} other {# lignes}}',
   'Légende sous une table : nombre de lignes affichées'),
  ('admin.table.rows', 'en',
   '{count, plural, one {# row} other {# rows}}',
   'Table caption: number of rows shown'),

  ('admin.table.truncated', 'fr',
   'Seules les {shown} premières lignes sont affichées. Affinez la recherche pour voir les autres.',
   'Légende sous une table bornée'),
  ('admin.table.truncated', 'en',
   'Only the first {shown} rows are shown. Narrow the search to see the others.',
   'Caption under a capped table'),

-- ============================================== 4a. questions fréquentes
  ('admin.faq.title', 'fr', 'Questions fréquentes', 'Titre de l''écran d''administration de la FAQ'),
  ('admin.faq.title', 'en', 'Frequently asked questions', 'FAQ admin screen heading'),

  ('admin.faq.intro', 'fr',
   'Les questions de la page d''accueil, dans l''ordre où elles s''y affichent. Seules les questions publiées sont visibles par un visiteur.',
   'Introduction de l''écran de la FAQ'),
  ('admin.faq.intro', 'en',
   'The questions on the home page, in the order they appear there. Visitors only see published questions.',
   'FAQ admin screen introduction'),

  ('admin.faq.new', 'fr', 'Ajouter une question', 'Bouton de l''écran de la FAQ'),
  ('admin.faq.new', 'en', 'Add a question', 'FAQ admin button'),

  ('admin.faq.empty', 'fr', 'Aucune question. La section ne s''affiche pas sur le site tant qu''il n''y en a pas.',
   'Écran de la FAQ, vide'),
  ('admin.faq.empty', 'en', 'No questions. The section stays hidden on the site until there is one.',
   'FAQ admin screen, empty'),

  ('admin.faq.question', 'fr', 'Question', 'Champ de l''écran de la FAQ'),
  ('admin.faq.question', 'en', 'Question', 'FAQ admin field'),
  ('admin.faq.answer', 'fr', 'Réponse', 'Champ de l''écran de la FAQ'),
  ('admin.faq.answer', 'en', 'Answer', 'FAQ admin field'),

  ('admin.faq.up', 'fr', 'Monter', 'Action de ligne : remonter une question dans l''ordre'),
  ('admin.faq.up', 'en', 'Move up', 'Row action: move a question up'),
  ('admin.faq.down', 'fr', 'Descendre', 'Action de ligne : descendre une question dans l''ordre'),
  ('admin.faq.down', 'en', 'Move down', 'Row action: move a question down'),

  ('admin.faq.delete', 'fr', 'Supprimer', 'Action de ligne : supprimer une question'),
  ('admin.faq.delete', 'en', 'Delete', 'Row action: delete a question'),
  ('admin.faq.delete.warning', 'fr',
   'Une question supprimée ne se récupère pas. Pour la retirer du site en la gardant, remettez-la en brouillon.',
   'Avertissement à côté de la suppression d''une question'),
  ('admin.faq.delete.warning', 'en',
   'A deleted question cannot be recovered. To take it off the site and keep it, set it back to draft.',
   'Warning next to FAQ deletion'),

  ('admin.faq.saved', 'fr', 'Question enregistrée.', 'Confirmation de l''écran de la FAQ'),
  ('admin.faq.saved', 'en', 'Question saved.', 'FAQ admin confirmation'),
  ('admin.faq.deleted', 'fr', 'Question supprimée.', 'Confirmation de l''écran de la FAQ'),
  ('admin.faq.deleted', 'en', 'Question deleted.', 'FAQ admin confirmation'),
  ('admin.faq.moved', 'fr', 'Ordre modifié.', 'Confirmation de l''écran de la FAQ'),
  ('admin.faq.moved', 'en', 'Order changed.', 'FAQ admin confirmation'),

  ('admin.faq.lang.hint', 'fr',
   'Le français est obligatoire. Une langue laissée vide retombe sur le français sur le site.',
   'Aide des champs traduisibles de la FAQ'),
  ('admin.faq.lang.hint', 'en',
   'French is required. A language left empty falls back to French on the site.',
   'Hint for translatable FAQ fields'),

-- ============================================== 4b. contenu du site
  ('admin.site.title', 'fr', 'Contenu du site public', 'Titre de l''écran de contenu du site'),
  ('admin.site.title', 'en', 'Public site content', 'Site content screen heading'),

  ('admin.site.intro', 'fr',
   'Tout ce que lit un visiteur, rassemblé par page. Chaque ligne mène au texte à corriger ; rien ici ne demande un développeur.',
   'Introduction de l''écran de contenu du site'),
  ('admin.site.intro', 'en',
   'Everything a visitor reads, gathered by page. Each row leads to the text to fix; nothing here needs a developer.',
   'Site content screen introduction'),

  ('admin.site.group.hero', 'fr', 'Bandeau d''accueil', 'Groupe de textes du site public'),
  ('admin.site.group.hero', 'en', 'Home page banner', 'Public site copy group'),
  ('admin.site.group.landing', 'fr', 'Page d''accueil', 'Groupe de textes du site public'),
  ('admin.site.group.landing', 'en', 'Home page', 'Public site copy group'),
  ('admin.site.group.schools', 'fr', 'Page établissements', 'Groupe de textes du site public'),
  ('admin.site.group.schools', 'en', 'Institutions page', 'Public site copy group'),
  ('admin.site.group.pricing', 'fr', 'Tarifs', 'Groupe de textes du site public'),
  ('admin.site.group.pricing', 'en', 'Pricing', 'Public site copy group'),
  ('admin.site.group.nav', 'fr', 'Barre du haut et pied de page', 'Groupe de textes du site public'),
  ('admin.site.group.nav', 'en', 'Top bar and footer', 'Public site copy group'),
  ('admin.site.group.demo', 'fr', 'Démonstration', 'Groupe de textes du site public'),
  ('admin.site.group.demo', 'en', 'Demo mode', 'Public site copy group'),
  ('admin.site.group.auth', 'fr', 'Connexion et inscription', 'Groupe de textes du site public'),
  ('admin.site.group.auth', 'en', 'Sign in and sign up', 'Public site copy group'),

  ('admin.site.strings', 'fr',
   '{count, plural, one {# texte} other {# textes}}',
   'Nombre de textes d''un groupe de l''écran de contenu du site'),
  ('admin.site.strings', 'en',
   '{count, plural, one {# text} other {# texts}}',
   'Number of texts in a site content group'),

  ('admin.site.hero.title', 'fr', 'Visuel du bandeau', 'Bloc de l''écran de contenu du site'),
  ('admin.site.hero.title', 'en', 'Banner visual', 'Site content screen block'),

  ('admin.site.hero.intro', 'fr',
   'Sans image choisie, le bandeau montre l''accueil réel de l''élève dans un cadre de téléphone — il suit donc le produit sans qu''on y touche. Une image de la médiathèque le remplace.',
   'Aide du choix de visuel du bandeau'),
  ('admin.site.hero.intro', 'en',
   'With no image chosen, the banner shows the real pupil home inside a phone frame, so it follows the product on its own. An image from the library replaces it.',
   'Hint for the banner visual picker'),

  ('admin.site.hero.none', 'fr', 'Aucune image : l''accueil réel de l''élève',
   'Premier choix de la liste des visuels du bandeau'),
  ('admin.site.hero.none', 'en', 'No image: the real pupil home',
   'First option in the banner visual list'),

  ('admin.site.hero.needsPublished', 'fr',
   'Seules les images publiées de la médiathèque sont proposées : une image en brouillon ne s''afficherait pas pour un visiteur.',
   'Aide du choix de visuel du bandeau'),
  ('admin.site.hero.needsPublished', 'en',
   'Only published library images are offered: a draft image would not show for a visitor.',
   'Hint for the banner visual picker'),

  ('admin.site.error.heroDraft', 'fr',
   'Cette image est encore en brouillon : un visiteur ne la verrait pas. Publiez-la depuis la médiathèque, puis choisissez-la ici.',
   'Refus du choix de visuel du bandeau'),
  ('admin.site.error.heroDraft', 'en',
   'That image is still a draft: a visitor would not see it. Publish it from the library, then choose it here.',
   'Banner visual picker refusal'),

  ('admin.site.faq.title', 'fr', 'Questions fréquentes', 'Bloc de l''écran de contenu du site'),
  ('admin.site.faq.title', 'en', 'Frequently asked questions', 'Site content screen block'),
  ('admin.site.faq.count', 'fr',
   '{count, plural, =0 {Aucune question publiée} one {# question publiée} other {# questions publiées}}',
   'Nombre de questions publiées, sur l''écran de contenu du site'),
  ('admin.site.faq.count', 'en',
   '{count, plural, =0 {No published question} one {# published question} other {# published questions}}',
   'Published FAQ count on the site content screen'),

  ('admin.site.plans.title', 'fr', 'Tarifs affichés', 'Bloc de l''écran de contenu du site'),
  ('admin.site.plans.title', 'en', 'Displayed pricing', 'Site content screen block'),
  ('admin.site.plans.intro', 'fr',
   'Les prix du site viennent des formules d''abonnement, jamais d''un texte : un prix recopié dans une phrase finirait par mentir.',
   'Renvoi de l''écran de contenu du site vers les formules'),
  ('admin.site.plans.intro', 'en',
   'Site prices come from the subscription plans, never from a text: a price copied into a sentence ends up lying.',
   'Pointer from the site content screen to the plans'),

  ('admin.site.view', 'fr', 'Voir le site public',
   'Lien de l''écran de contenu du site vers la page d''accueil'),
  ('admin.site.view', 'en', 'View the public site',
   'Link from the site content screen to the home page'),

  ('admin.site.open', 'fr', 'Ouvrir', 'Action de ligne : ouvrir un groupe de textes'),
  ('admin.site.open', 'en', 'Open', 'Row action: open a group of texts'),

-- ====================== 4c. actions du journal (dont trois qui manquaient)
-- `plan_created`, `plan_updated` et `plan_deleted` sont inscrites au journal
-- depuis la PR 21, mais leurs libellés n'avaient jamais été livrés : l'écran du
-- journal affichait la clé brute. Les trois actions de la FAQ arrivent avec les
-- leurs.
  ('admin.journal.action.plan_created', 'fr', 'Formule créée', 'Action du journal'),
  ('admin.journal.action.plan_created', 'en', 'Plan created', 'Audit log action'),
  ('admin.journal.action.plan_updated', 'fr', 'Formule modifiée', 'Action du journal'),
  ('admin.journal.action.plan_updated', 'en', 'Plan updated', 'Audit log action'),
  ('admin.journal.action.plan_deleted', 'fr', 'Formule supprimée', 'Action du journal'),
  ('admin.journal.action.plan_deleted', 'en', 'Plan deleted', 'Audit log action'),
  ('admin.journal.action.faq_created', 'fr', 'Question fréquente ajoutée', 'Action du journal'),
  ('admin.journal.action.faq_created', 'en', 'FAQ question added', 'Audit log action'),
  ('admin.journal.action.faq_updated', 'fr', 'Question fréquente modifiée', 'Action du journal'),
  ('admin.journal.action.faq_updated', 'en', 'FAQ question updated', 'Audit log action'),
  ('admin.journal.action.faq_deleted', 'fr', 'Question fréquente supprimée', 'Action du journal'),
  ('admin.journal.action.faq_deleted', 'en', 'FAQ question deleted', 'Audit log action'),

-- =============== 4d. deux groupes de réglages qui n'avaient pas d'intitulé
-- `lecture` existe depuis la design v1 (longueur d'une page, reprise de
-- lecture, définitions) et `site` arrive avec le visuel du bandeau. L'écran des
-- réglages affiche `t('admin.settings.group.<id>')` : sans la clé, il affichait
-- la clé.
  ('admin.settings.group.lecture', 'fr', 'Lecture', 'Groupe de réglages'),
  ('admin.settings.group.lecture', 'en', 'Reading', 'Settings group'),
  ('admin.settings.group.site', 'fr', 'Site public', 'Groupe de réglages'),
  ('admin.settings.group.site', 'en', 'Public site', 'Settings group'),

-- ============================================== 5. refus de la base
  -- Ce message ne peut PAS montrer une accolade orpheline en exemple : il
  -- serait lui-même refusé par la règle qu'il explique. Il décrit donc le
  -- geste.
  ('error.OL061', 'fr',
   'Ce texte a des accolades déséquilibrées : chaque accolade ouvrante doit avoir sa fermante. Relisez-les avant d''enregistrer.',
   'Refus OL061 : syntaxe ICU, accolades'),
  ('error.OL061', 'en',
   'This text has unbalanced braces: every opening brace needs its closing one. Check them before saving.',
   'OL061 refusal: ICU syntax, braces'),

  ('error.OL062', 'fr',
   'Le pluriel de ce texte est incomplet. Il faut une branche « other », et des sélecteurs connus : {count, plural, one {# question} other {# questions}}.',
   'Refus OL062 : syntaxe ICU, pluriel'),
  ('error.OL062', 'en',
   'The plural in this text is incomplete. It needs an "other" branch and known selectors: {count, plural, one {# question} other {# questions}}.',
   'OL062 refusal: ICU syntax, plural'),

  ('error.OL063', 'fr',
   'Ce texte contient un trou que le produit ne sait pas remplir. Un trou est un seul mot entre accolades, sans espace ni accent : {prenom}.',
   'Refus OL063 : syntaxe ICU, trou ou format inconnu'),
  ('error.OL063', 'en',
   'This text contains a placeholder the product cannot fill. A placeholder is a single word in braces, no spaces: {firstName}.',
   'OL063 refusal: ICU syntax, placeholder or unknown format'),

  ('error.OL064', 'fr',
   'Ce déplacement n''est pas possible : la question est déjà à cette extrémité de la liste.',
   'Refus OL064 : déplacement d''une question fréquente'),
  ('error.OL064', 'en',
   'That move is not possible: the question is already at that end of the list.',
   'OL064 refusal: moving a FAQ question')
on conflict (key, lang) do nothing;

-- ---------------------------------------------------------------------------
-- DEUX ENTRÉES DE LA COLONNE S'APPELAIENT « TEXTES ».
--
-- `admin.nav.texts` (les textes de lecture, du contenu pédagogique) et
-- `admin.nav.strings` (les libellés de l'interface) portaient le même mot. Avec
-- les groupes nommés, l'ambiguïté se voit : « Contenu › Textes » et
-- « Référentiels › Textes ».
--
-- Mis à jour SEULEMENT si la valeur est encore celle de la migration d'origine :
-- un libellé déjà corrigé par Aïda ne se réécrit pas sous elle.
update public.ui_strings
   set value = 'Textes de l''interface'
 where key = 'admin.nav.strings' and lang = 'fr' and value = 'Textes';

update public.ui_strings
   set value = 'Interface texts'
 where key = 'admin.nav.strings' and lang = 'en' and value = 'Texts';
