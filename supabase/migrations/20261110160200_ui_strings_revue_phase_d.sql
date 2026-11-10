-- TEXTES DE LA REVUE DE LA PHASE D.
--
-- Aucun de ces écrans n'écrit une phrase dans le code : chaque libellé ajouté
-- par la revue passe par `ui_strings`, donc par l'administration, donc par
-- Aïda. C'est la règle du projet, et c'est aussi ce qui permet de corriger un
-- mot sans redéployer.
--
-- `on conflict do nothing` : un rejeu de migration n'écrase pas une correction
-- déjà faite depuis l'administration.

insert into public.ui_strings (key, lang, value, context) values
  -- ---------------------------------------------------------- tableau de bord
  -- Un comptage refusé par la base n'est pas un comptage à zéro : l'écran doit
  -- pouvoir dire qu'il ne sait pas.
  ('admin.counts.unavailable', 'fr', '{label} : nombre indisponible',
   'Tableau de bord, comptage refusé par la base'),
  ('admin.counts.unavailable', 'en', '{label}: count unavailable',
   'Dashboard, count refused by the database'),

  -- ------------------------------------------------------- retour sur réponse
  ('practice.correct.answer', 'fr', 'La bonne réponse : {answer}',
   'Panneau de retour : la bonne réponse, une fois la question réglée'),
  ('practice.correct.answer', 'en', 'The correct answer: {answer}',
   'Feedback panel: the correct answer, once the question is settled'),

  ('practice.reread', 'fr', 'Relire le texte',
   'Lien vers le texte source d''une question de compréhension'),
  ('practice.reread', 'en', 'Read the text again',
   'Link to the source text of a comprehension question'),

  -- --------------------------------------------------------- fin de série
  ('practice.done.praise', 'fr', 'Série terminée. Tu as travaillé, ça compte.',
   'Message de l''avatar en fin de série'),
  ('practice.done.praise', 'en', 'Series finished. You put in the work, and that counts.',
   'Avatar message at the end of a series'),
  ('practice.done.perfect', 'fr', 'Tout juste, du début à la fin. Bravo !',
   'Message de l''avatar en fin de série sans aucune erreur'),
  ('practice.done.perfect', 'en', 'Right from start to finish. Well done!',
   'Avatar message at the end of a flawless series'),
  ('practice.done.score', 'fr', 'Tu as réussi {correct} questions sur {total}.',
   'Score de fin de série, dit positivement'),
  ('practice.done.score', 'en', 'You got {correct} questions out of {total}.',
   'End-of-series score, phrased positively'),
  ('practice.done.badges', 'fr', 'Gagné pendant cette série',
   'Titre des badges obtenus pendant la série'),
  ('practice.done.badges', 'en', 'Earned during this series',
   'Heading for badges earned during the series'),
  ('practice.done.next', 'fr', 'Faire une autre série',
   'Action principale de l''écran de fin de série'),
  ('practice.done.next', 'en', 'Do another series',
   'Main action on the end-of-series screen'),
  ('practice.done.home', 'fr', 'Retour à l''accueil',
   'Action secondaire de l''écran de fin de série'),
  ('practice.done.home', 'en', 'Back to home',
   'Secondary action on the end-of-series screen'),

  -- ----------------------------------------------------- exercice du jour
  ('child.home.daily.done', 'fr', 'Fait aujourd''hui',
   'Accueil : la série du jour est terminée'),
  ('child.home.daily.done', 'en', 'Done today',
   'Home: today''s series is finished'),
  ('child.home.daily.another', 'fr', 'Encore une série ?',
   'Accueil : proposition d''une série supplémentaire'),
  ('child.home.daily.another', 'en', 'One more series?',
   'Home: offer of an extra series'),
  ('child.home.daily.another.meta', 'fr', 'Cette fois en {subject}.',
   'Accueil : matière de la série supplémentaire'),
  ('child.home.daily.another.meta', 'en', 'This time in {subject}.',
   'Home: subject of the extra series'),

  -- ---------------------------------------------------------------- badges
  ('badges.see.all', 'fr', 'Voir tous mes badges', 'Lien vers la galerie de badges'),
  ('badges.see.all', 'en', 'See all my badges', 'Link to the badge gallery'),
  ('badges.rail.none', 'fr', 'Aucun badge publié pour l''instant.',
   'Accueil : la carte des badges quand il n''y en a aucun'),
  ('badges.rail.none', 'en', 'No badges published yet.',
   'Home: badge card when there is none'),
  ('badges.count', 'fr', '{earned} badges gagnés sur {total}',
   'Galerie : nombre de badges gagnés'),
  ('badges.count', 'en', '{earned} of {total} badges earned',
   'Gallery: number of badges earned'),

  -- ------------------------------------------------------------ progression
  ('progress.badges', 'fr', 'Mes badges gagnés', 'Progression : titre des badges gagnés'),
  ('progress.badges', 'en', 'Badges I have earned', 'Progress: heading for earned badges'),

  -- ------------------------------------------------------------ filtres cours
  -- Les deux rangées commençaient toutes les deux par « Tout », sans dire tout
  -- DE QUOI. Elles portent maintenant leur nom.
  ('courses.filter.type', 'fr', 'Type', 'Cours : nom de la rangée de filtres par type'),
  ('courses.filter.type', 'en', 'Type', 'Courses: name of the type filter row'),
  ('courses.filter.subject', 'fr', 'Matière', 'Cours : nom de la rangée de filtres par matière'),
  ('courses.filter.subject', 'en', 'Subject', 'Courses: name of the subject filter row'),

  -- ---------------------------------------------------------------- aide
  -- Le numéro est séparé de sa description : `tel:` ne supporte ni espace ni
  -- tiret, et un numéro d''urgence ne doit pas dépendre de la ponctuation
  -- d''une traduction.
  ('help.line.119.number', 'fr', '119', 'Numéro de l''enfance en danger'),
  ('help.line.119.number', 'en', '119', 'French child protection helpline number'),
  ('help.line.119.what', 'fr', 'Enfance en danger, jour et nuit',
   'Ce que fait le 119'),
  ('help.line.119.what', 'en', 'Children in danger, day and night',
   'What 119 is for'),
  ('help.line.3114.number', 'fr', '3114', 'Numéro de la prévention du suicide'),
  ('help.line.3114.number', 'en', '3114', 'French suicide prevention line number'),
  ('help.line.3114.what', 'fr', 'Prévention du suicide, jour et nuit',
   'Ce que fait le 3114'),
  ('help.line.3114.what', 'en', 'Suicide prevention, day and night',
   'What 3114 is for'),
  ('help.line.15.number', 'fr', '15', 'Numéro des urgences médicales'),
  ('help.line.15.number', 'en', '15', 'French medical emergency number'),
  ('help.line.15.what', 'fr', 'Urgences médicales', 'Ce que fait le 15'),
  ('help.line.15.what', 'en', 'Medical emergencies', 'What 15 is for'),

  -- ---------------------------------------------------------------- lecture
  ('reading.words.help', 'fr',
   'Les flèches passent d''un mot à l''autre. Entrée ou Espace lit le mot choisi.',
   'Aide de navigation au clavier dans le texte'),
  ('reading.words.help', 'en',
   'The arrow keys move from word to word. Enter or Space reads the chosen word.',
   'Keyboard navigation help inside the text'),
  ('reading.back.to.questions', 'fr', 'Revenir aux questions',
   'Écran de lecture ouvert depuis une question'),
  ('reading.back.to.questions', 'en', 'Back to the questions',
   'Reading screen opened from a question'),

  -- ---------------------------------------------------------------- avatar
  ('avatar.preview', 'fr', 'Voilà ton avatar.', 'Légende de l''aperçu de l''avatar'),
  ('avatar.preview', 'en', 'Here is your avatar.', 'Avatar preview caption')
on conflict (key, lang) do nothing;
