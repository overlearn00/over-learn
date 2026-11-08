-- TEXTES D'INTERFACE DE LA DESIGN V1, et RELECTURE DU TON.
--
-- Deux choses dans ce fichier, et elles vont ensemble.
--
-- 1. LES NOUVEAUX ÉCRANS. Barre d'onglets, accueil de l'élève, écran de lecture
--    paginé, bibliothèque « Cours », éditeur de leçons. Rien n'est écrit dans le
--    code : chaque libellé est une clé, qu'Aïda peut corriger sans déploiement.
--
-- 2. LE TON, revu d'après la charte. Deux registres, et ils ne se mélangent
--    pas : tutoiement court et encourageant pour l'élève, vouvoiement factuel
--    pour les parents. Et un interdit explicite : JAMAIS « Faux ».
--
--    « Ce n'est pas la bonne réponse » est une correction. « Pas tout à fait… »
--    est une invitation à regarder l'explication. Les deux disent la même
--    chose au système ; une seule des deux donne envie de recommencer.
--
-- LE NOM DU PRODUIT change d'orthographe : « Over’learn », avec l'apostrophe
-- typographique et le « l » minuscule, comme dans la charte. Il n'est écrit
-- qu'ICI — le logotype le lit dans `app.name`, et le jour où le nom change
-- (INPI, domaine, stores), cette ligne est la seule à modifier.

-- ======================================================= 1. le nom
update public.ui_strings set value = 'Over’learn' where key = 'app.name';

update public.ui_strings
   set value = 'Over’learn ne lit pas ce que tu écris et ne prévient personne à ta place : c''est à toi d''appeler ou d''en parler.'
 where key = 'help.note' and lang = 'fr';

update public.ui_strings
   set value = 'Over’learn does not read what you write and does not alert anyone for you: calling or talking about it is up to you.'
 where key = 'help.note' and lang = 'en';

-- ======================================================= 2. le ton
-- Réussite : la charte donne l'exemple, « Bien vu ! ».
update public.ui_strings set value = 'Bien vu !'
 where key = 'practice.correct' and lang = 'fr';
update public.ui_strings set value = 'Nicely spotted!'
 where key = 'practice.correct' and lang = 'en';

-- Erreur : jamais « Faux », jamais « ce n'est pas la bonne réponse ».
update public.ui_strings set value = 'Pas tout à fait…'
 where key = 'practice.wrong' and lang = 'fr';
update public.ui_strings set value = 'Not quite…'
 where key = 'practice.wrong' and lang = 'en';

update public.ui_strings
   set value = 'Il te reste {count} essai. Relis la question, tu y es presque.'
 where key = 'practice.try.again' and lang = 'fr';
update public.ui_strings
   set value = 'You have {count} try left. Read the question again, you are close.'
 where key = 'practice.try.again' and lang = 'en';

-- Essais épuisés : constater, pas reprocher. Et renvoyer vers l'explication,
-- qui est la promesse du produit.
update public.ui_strings
   set value = 'C''est la fin des essais pour cette question. Regarde l''explication : c''est là que tout se joue.'
 where key = 'error.OL013' and lang = 'fr';
update public.ui_strings
   set value = 'No tries left for this question. Have a look at the explanation — that is where it all happens.'
 where key = 'error.OL013' and lang = 'en';

-- ======================================================= 3. nouveaux textes
insert into public.ui_strings (key, lang, value, context) values
  -- ------------------------------------------------ barre d'onglets
  ('nav.tab.home', 'fr', 'Accueil', 'Onglet du mode enfant'),
  ('nav.tab.home', 'en', 'Home', 'Child mode tab'),
  ('nav.tab.exercises', 'fr', 'Exercices', 'Onglet du mode enfant'),
  ('nav.tab.exercises', 'en', 'Exercises', 'Child mode tab'),
  ('nav.tab.courses', 'fr', 'Cours', 'Onglet du mode enfant'),
  ('nav.tab.courses', 'en', 'Lessons', 'Child mode tab'),
  ('nav.tab.progress', 'fr', 'Progression', 'Onglet du mode enfant'),
  ('nav.tab.progress', 'en', 'Progress', 'Child mode tab'),
  ('nav.tabs.label', 'fr', 'Navigation principale', 'Nom de la barre d''onglets pour les lecteurs d''écran'),
  ('nav.tabs.label', 'en', 'Main navigation', 'Tab bar name for screen readers'),

  -- ------------------------------------------------ accueil de l'élève
  ('child.home.hello', 'fr', 'Bonjour', 'Salutation au-dessus du prénom'),
  ('child.home.hello', 'en', 'Hello', 'Greeting above the first name'),
  ('child.home.streak', 'fr', 'Série : {days} jours', 'Pastille or de la série en cours'),
  ('child.home.streak', 'en', 'Streak: {days} days', 'Gold streak chip'),
  ('child.home.streak.one', 'fr', 'Série : 1 jour', 'Pastille de série, premier jour'),
  ('child.home.streak.one', 'en', 'Streak: 1 day', 'Streak chip, first day'),

  ('child.home.daily', 'fr', 'Exercice du jour', 'Sur-titre de la carte principale'),
  ('child.home.daily', 'en', 'Today''s exercise', 'Eyebrow of the main card'),
  ('child.home.daily.title', 'fr', 'Questions de {subject}', 'Titre de la carte de l''exercice du jour'),
  ('child.home.daily.title', 'en', '{subject} questions', 'Title of today''s exercise card'),
  ('child.home.daily.meta', 'fr', '{count} questions · environ {minutes} min', 'Nombre de questions et durée'),
  ('child.home.daily.meta', 'en', '{count} questions · about {minutes} min', 'Question count and duration'),
  ('child.home.daily.meta.one', 'fr', '1 question · environ {minutes} min', 'Une seule question'),
  ('child.home.daily.meta.one', 'en', '1 question · about {minutes} min', 'A single question'),
  ('child.home.daily.empty', 'fr', 'Rien de nouveau aujourd''hui. Tu peux relire un cours.', 'Aucun exercice jouable'),
  ('child.home.daily.empty', 'en', 'Nothing new today. You can read a lesson again.', 'No playable exercise'),

  ('child.home.subjects', 'fr', 'Mes matières', 'Titre de section'),
  ('child.home.subjects', 'en', 'My subjects', 'Section title'),
  ('child.home.resume', 'fr', 'Reprendre une ressource', 'Titre de section'),
  ('child.home.resume', 'en', 'Pick up where you left off', 'Section title'),
  ('child.home.resume.empty', 'fr', 'Tu n''as encore rien commencé. Ouvre un cours quand tu veux.', 'Aucune lecture en cours'),
  ('child.home.resume.empty', 'en', 'You have not started anything yet. Open a lesson whenever you like.', 'No reading in progress'),

  -- ------------------------------------------------ bibliothèque « Cours »
  ('courses.title', 'fr', 'Cours', 'Titre de la bibliothèque'),
  ('courses.title', 'en', 'Lessons', 'Library title'),
  ('courses.intro', 'fr', 'Les textes et les leçons de ton niveau.', 'Sous-titre de la bibliothèque'),
  ('courses.intro', 'en', 'The texts and lessons for your level.', 'Library subtitle'),
  ('courses.empty', 'fr', 'Rien pour ton niveau, pour l''instant. Ça arrive.', 'Bibliothèque vide'),
  ('courses.empty', 'en', 'Nothing for your level yet. It is coming.', 'Empty library'),
  ('courses.filter.all', 'fr', 'Tout', 'Filtre de la bibliothèque'),
  ('courses.filter.all', 'en', 'All', 'Library filter'),
  ('courses.filter.texts', 'fr', 'Textes', 'Filtre de la bibliothèque'),
  ('courses.filter.texts', 'en', 'Texts', 'Library filter'),
  ('courses.filter.lessons', 'fr', 'Leçons', 'Filtre de la bibliothèque'),
  ('courses.filter.lessons', 'en', 'Lessons', 'Library filter'),
  ('courses.progress', 'fr', '{read} pages lues sur {total}', 'Avancement d''une ressource'),
  ('courses.progress', 'en', '{read} of {total} pages read', 'Resource progress'),
  ('courses.progress.none', 'fr', 'Pas encore commencé', 'Avancement nul'),
  ('courses.progress.none', 'en', 'Not started yet', 'No progress'),
  ('courses.completed', 'fr', 'Terminé', 'Ressource lue en entier'),
  ('courses.completed', 'en', 'Finished', 'Resource read in full'),

  -- ------------------------------------------------ type de ressource
  ('resource.type.text', 'fr', 'Texte thématique', 'Pastille d''étiquette'),
  ('resource.type.text', 'en', 'Themed text', 'Label chip'),
  ('resource.type.lesson', 'fr', 'Leçon', 'Pastille d''étiquette'),
  ('resource.type.lesson', 'en', 'Lesson', 'Label chip'),
  -- Le point médian est DANS la chaîne, et non concaténé dans l'écran : une
  -- autre langue peut vouloir un autre séparateur, ou un autre ordre.
  ('resource.meta', 'fr', '{subject} · {type}', 'Matière et type d''une ressource'),
  ('resource.meta', 'en', '{subject} · {type}', 'Subject and type of a resource'),

  -- ------------------------------------------------ écran de lecture
  ('reading.page.counter', 'fr', 'Page {current} sur {total}', 'Position dans la ressource'),
  ('reading.page.counter', 'en', 'Page {current} of {total}', 'Position in the resource'),
  ('reading.page.next', 'fr', 'Page suivante', 'Navigation dans la ressource'),
  ('reading.page.next', 'en', 'Next page', 'Navigation in the resource'),
  ('reading.page.previous', 'fr', 'Page précédente', 'Navigation dans la ressource'),
  ('reading.page.previous', 'en', 'Previous page', 'Navigation in the resource'),
  ('reading.size.bigger', 'fr', 'A+', 'Bouton d''agrandissement, libellé court'),
  ('reading.size.bigger', 'en', 'A+', 'Enlarge button, short label'),
  ('reading.size.bigger.label', 'fr', 'Agrandir le texte', 'Nom du bouton pour les lecteurs d''écran'),
  ('reading.size.bigger.label', 'en', 'Enlarge the text', 'Button name for screen readers'),
  ('reading.size.smaller', 'fr', 'A−', 'Bouton de réduction, libellé court'),
  ('reading.size.smaller', 'en', 'A−', 'Shrink button, short label'),
  ('reading.size.smaller.label', 'fr', 'Réduire le texte', 'Nom du bouton pour les lecteurs d''écran'),
  ('reading.size.smaller.label', 'en', 'Shrink the text', 'Button name for screen readers'),
  ('reading.font.dys', 'fr', 'Police dys', 'Bouton de bascule vers une police de confort'),
  ('reading.font.dys', 'en', 'Dys typeface', 'Toggle to a comfort typeface'),
  ('reading.font.dys.off', 'fr', 'Police normale', 'Retour à la police d''interface'),
  ('reading.font.dys.off', 'en', 'Normal typeface', 'Back to the interface typeface'),
  ('reading.word.hint', 'fr', 'Touche un mot pour l''écouter.', 'Aide de l''avatar sur l''écran de lecture'),
  ('reading.word.hint', 'en', 'Tap a word to hear it.', 'Avatar hint on the reading screen'),
  ('reading.word.hint.definitions', 'fr', 'Touche un mot pour l''écouter ou voir sa définition.', 'Variante quand les définitions existent'),
  ('reading.word.hint.definitions', 'en', 'Tap a word to hear it or see its meaning.', 'Variant when definitions exist'),
  ('reading.to.questions', 'fr', 'Passer aux questions', 'Bouton d''action de l''écran de lecture'),
  ('reading.to.questions', 'en', 'Go to the questions', 'Action button of the reading screen'),
  ('reading.finished', 'fr', 'Tu as tout lu. Bien vu !', 'Dernière page atteinte'),
  ('reading.finished', 'en', 'You read it all. Nicely done!', 'Last page reached'),
  ('speech.listen', 'fr', 'Écouter', 'Bouton de lecture à voix haute, libellé court'),
  ('speech.listen', 'en', 'Listen', 'Read-aloud button, short label'),

  -- ------------------------------------------------ sections de leçon
  ('lesson.kind.notion', 'fr', 'Notion', 'Nature d''une section de leçon'),
  ('lesson.kind.notion', 'en', 'Concept', 'Kind of lesson section'),
  ('lesson.kind.exemple', 'fr', 'Exemple', 'Nature d''une section de leçon'),
  ('lesson.kind.exemple', 'en', 'Example', 'Kind of lesson section'),
  ('lesson.kind.astuce', 'fr', 'Astuce', 'Nature d''une section de leçon'),
  ('lesson.kind.astuce', 'en', 'Tip', 'Kind of lesson section'),

  -- ------------------------------------------------ administration des leçons
  ('admin.nav.lessons', 'fr', 'Leçons', 'Navigation de l''administration'),
  ('admin.nav.lessons', 'en', 'Lessons', 'Admin navigation'),
  ('admin.lessons.title', 'fr', 'Leçons', 'Titre de la liste'),
  ('admin.lessons.title', 'en', 'Lessons', 'List title'),
  ('admin.lessons.new', 'fr', 'Nouvelle leçon', 'Action de la liste'),
  ('admin.lessons.new', 'en', 'New lesson', 'List action'),
  ('admin.lessons.empty', 'fr', 'Aucune leçon ne correspond à ce filtre.', 'Liste vide'),
  ('admin.lessons.empty', 'en', 'No lesson matches this filter.', 'Empty list'),
  ('admin.lesson.new.title', 'fr', 'Nouvelle leçon', 'Titre de l''éditeur'),
  ('admin.lesson.new.title', 'en', 'New lesson', 'Editor title'),
  ('admin.lesson.edit.title', 'fr', 'Modifier la leçon', 'Titre de l''éditeur'),
  ('admin.lesson.edit.title', 'en', 'Edit the lesson', 'Editor title'),
  ('admin.lesson.heading', 'fr', 'Titre', 'Champ de l''éditeur'),
  ('admin.lesson.heading', 'en', 'Title', 'Editor field'),
  ('admin.lesson.slug', 'fr', 'Identifiant d''adresse', 'Champ de l''éditeur'),
  ('admin.lesson.slug', 'en', 'Address identifier', 'Editor field'),
  ('admin.lesson.summary', 'fr', 'Résumé', 'Champ de l''éditeur'),
  ('admin.lesson.summary', 'en', 'Summary', 'Editor field'),
  ('admin.lesson.summary.hint', 'fr', 'Ce que la leçon apprend, en une phrase. C''est ce que l''élève lit dans la bibliothèque avant d''ouvrir.', 'Aide du champ'),
  ('admin.lesson.summary.hint', 'en', 'What the lesson teaches, in one sentence. This is what the pupil reads in the library before opening it.', 'Field hint'),
  ('admin.lesson.sections', 'fr', 'Sections', 'Titre de section de l''éditeur'),
  ('admin.lesson.sections', 'en', 'Sections', 'Editor section title'),
  ('admin.lesson.sections.hint', 'fr', 'Une section fait une page à l''écran. Découpez là où l''idée change, pas au nombre de lignes.', 'Aide des sections'),
  ('admin.lesson.sections.hint', 'en', 'One section is one page on screen. Split where the idea changes, not by line count.', 'Sections hint'),
  ('admin.lesson.section.heading', 'fr', 'Titre de la section {number}', 'Champ de section'),
  ('admin.lesson.section.heading', 'en', 'Title of section {number}', 'Section field'),
  ('admin.lesson.section.body', 'fr', 'Contenu de la section {number}', 'Champ de section'),
  ('admin.lesson.section.body', 'en', 'Content of section {number}', 'Section field'),
  ('admin.lesson.section.kind', 'fr', 'Nature de la section {number}', 'Champ de section'),
  ('admin.lesson.section.kind', 'en', 'Kind of section {number}', 'Section field'),
  ('admin.lesson.section.kind.none', 'fr', 'Sans mention', 'Valeur vide de la nature'),
  ('admin.lesson.section.kind.none', 'en', 'No label', 'Empty kind value'),
  ('admin.lesson.section.add', 'fr', 'Ajouter une section', 'Action de l''éditeur'),
  ('admin.lesson.section.add', 'en', 'Add a section', 'Editor action'),
  ('admin.lesson.section.count', 'fr', '{count} sections, donc {count} pages pour l''élève.', 'Compte des sections'),
  ('admin.lesson.section.count', 'en', '{count} sections, so {count} pages for the pupil.', 'Section count'),
  ('admin.import.template.lesson', 'fr', 'Modèle des leçons', 'Modèle CSV à télécharger'),
  ('admin.import.template.lesson', 'en', 'Lessons template', 'CSV template to download'),
  ('admin.import.kind.lesson', 'fr', 'Leçons', 'Type d''import'),
  ('admin.import.kind.lesson', 'en', 'Lessons', 'Import kind'),
  ('admin.import.lesson.hint', 'fr', 'Une ligne par section. Les lignes qui portent le même identifiant forment la même leçon, dans l''ordre du fichier.', 'Aide propre à l''import des leçons'),
  ('admin.import.lesson.hint', 'en', 'One row per section. Rows sharing an identifier form the same lesson, in file order.', 'Lesson import hint'),

  -- ------------------------------------------------ erreurs nouvelles
  ('error.OL052', 'fr', 'Cette page n''existe pas dans cette ressource.', 'Page hors de la ressource'),
  ('error.OL052', 'en', 'That page does not exist in this resource.', 'Page outside the resource')
on conflict (key, lang) do nothing;

-- La maquette écrit « Salut [Prénom] » sans point d'exclamation : le ton est
-- déjà dans le mot, et un point d'exclamation à chaque ouverture finit par
-- sonner faux.
update public.ui_strings set value = 'Salut {name}'
 where key = 'child.home.greeting' and lang = 'fr';
update public.ui_strings set value = 'Hi {name}'
 where key = 'child.home.greeting' and lang = 'en';

-- ======================================================= 4. ce qui change de nom
-- L'onglet s'appelle « Cours » : « Lire un texte » décrivait une action, pas un
-- endroit, et la bibliothèque contient maintenant aussi des leçons.
update public.ui_strings set value = 'Cours'  where key = 'child.menu.read' and lang = 'fr';
update public.ui_strings set value = 'Lessons' where key = 'child.menu.read' and lang = 'en';

-- Nom de la zone de texte de l'écran de lecture. Elle défile toute seule, et
-- elle peut recevoir le focus pour être défilable au clavier : un conteneur
-- défilant sans nom ne s'annonce que « région », ce qui n'aide personne.
insert into public.ui_strings (key, lang, value, context) values
  ('reading.panel', 'fr', 'Texte à lire', 'Nom de la zone de lecture pour les lecteurs d''écran'),
  ('reading.panel', 'en', 'Text to read', 'Reading area name for screen readers')
on conflict (key, lang) do nothing;

-- Singulier de l'avancement. Le paquet i18n n'a pas de règle de pluriel — et
-- n'en aura pas tant que deux langues suffisent : une clé par forme reste
-- lisible pour Aïda, une règle de pluriel ne le serait pas.
insert into public.ui_strings (key, lang, value, context) values
  ('courses.progress.one', 'fr', '1 page lue sur {total}', 'Avancement : une seule page lue'),
  ('courses.progress.one', 'en', '1 of {total} pages read', 'Progress: a single page read')
on conflict (key, lang) do nothing;
