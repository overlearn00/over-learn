-- ============================================================================
-- LE CHOIX DU THÈME, ET L'APERÇU DU BANDEAU.
--
-- Huit clés, et une seule raison d'être ici : un libellé affiché vit dans
-- `ui_strings`, jamais dans le code. Aïda les corrige depuis
-- /admin/textes-interface, sans développeur et sans déploiement.
--
-- 1. LE THÈME (cinq clés). « Automatique » est le défaut, et c'est pour cela
--    qu'il est nommé : l'application suivait `prefers-color-scheme` sans le
--    dire, donc un parent qui voulait lire en clair sur un téléphone réglé en
--    sombre n'avait aucun recours. Trois positions et non deux — « clair » et
--    « automatique » ne sont pas la même chose.
--
--    « Couleurs de l'écran » côté élève, et non « Thème » : le mot « thème »
--    désigne déjà autre chose dans ce produit (la table `themes`, les thèmes
--    de contenu), et un enfant de CP ne le lit pas de la même façon.
--
-- 2. L'APERÇU DU BANDEAU (deux clés). Le figurant de l'accueil empruntait les
--    textes de l'écran réel. Deux défauts relevés sur le site en ligne :
--    la bulle affichait `child.home.placeholder` — « Les exercices arrivent
--    très bientôt », qui est le texte d'un écran VIDE — et la salutation était
--    doublée, « Bonjour » puis « Salut Lina ». Sur la page qui doit convaincre
--    un parent, le produit s'annonçait donc comme pas encore prêt.
--
--    Des clés propres, et non une correction des clés de l'enfant : les deux
--    écrans n'ont pas le même travail. Celui de l'enfant accueille quelqu'un
--    qui a déjà un compte ; l'aperçu doit donner envie d'en créer un.
-- ============================================================================

insert into public.ui_strings (key, lang, value, context) values

  ('theme.title', 'fr', 'Thème',
   'Titre du réglage clair / sombre, barre du site et réglages du parent'),
  ('theme.title', 'en', 'Theme',
   'Title of the light / dark setting, site header and parent settings'),

  ('theme.auto', 'fr', 'Automatique',
   'Valeur par défaut du thème : suivre le réglage du système'),
  ('theme.auto', 'en', 'Automatic',
   'Default theme value: follow the system setting'),

  ('theme.light', 'fr', 'Clair',
   'Thème clair, forcé quel que soit le réglage du système'),
  ('theme.light', 'en', 'Light',
   'Light theme, forced whatever the system setting is'),

  ('theme.dark', 'fr', 'Sombre',
   'Thème sombre, forcé quel que soit le réglage du système'),
  ('theme.dark', 'en', 'Dark',
   'Dark theme, forced whatever the system setting is'),

  ('theme.hint', 'fr',
   'Automatique suit le réglage de votre téléphone ou de votre ordinateur.',
   'Aide sous le choix du thème, dans les réglages du parent'),
  ('theme.hint', 'en',
   'Automatic follows your phone or computer setting.',
   'Hint under the theme choice, in the parent settings'),

  ('child.settings.theme', 'fr', 'Couleurs de l''écran',
   'Choix clair / sombre sur l''écran de confort de lecture de l''élève'),
  ('child.settings.theme', 'en', 'Screen colours',
   'Light / dark choice on the pupil''s reading comfort screen'),

  ('site.preview.greeting', 'fr', 'Salut {name}',
   'Salutation de l''accueil en figurant, dans le cadre de téléphone de la page d''accueil'),
  ('site.preview.greeting', 'en', 'Hi {name}',
   'Greeting of the stand-in home screen, in the phone frame of the landing page'),

  ('site.preview.message', 'fr',
   'Aujourd''hui, une lecture et quelques questions. Avec l''explication après chaque réponse.',
   'Message de la bulle de l''avatar dans l''aperçu de la page d''accueil'),
  ('site.preview.message', 'en',
   'Today, a reading and a few questions. With the explanation after every answer.',
   'Message in the avatar bubble of the landing page preview'),

  -- ---------------------------------------------------------------------------
  -- 3. L'APERÇU DES COULEURS (/dev/couleurs), page de chantier fermée par
  --    défaut. Trois questions y attendent Aïda, et chacune demande une
  --    couleur qui n'est pas dans la charte v2 : elles ne s'inventent pas dans
  --    le code. Les textes passent par ui_strings comme tout le reste — c'est
  --    elle qui les relira, et elle doit pouvoir les reformuler.
  -- ---------------------------------------------------------------------------

  ('design.preview.title', 'fr', 'Les couleurs, clair et sombre',
   'Titre de la page de chantier /dev/couleurs'),
  ('design.preview.title', 'en', 'The colours, light and dark',
   'Title of the /dev/couleurs workbench page'),

  ('design.preview.intro', 'fr',
   'Ce que le produit livre aujourd''hui, dans les deux modes, côte à côte. La charte a quatre couleurs et le corail est réservé au bouton qui fait avancer : il en reste trois pour tout distinguer. Les trois questions du bas demandent une couleur de plus, et c''est à vous de la décider.',
   'Chapeau de /dev/couleurs'),
  ('design.preview.intro', 'en',
   'What the product ships today, in both modes, side by side. The charter has four colours and coral is reserved for the button that moves things forward: three are left to tell everything apart. The three questions below need one more colour, and that is yours to decide.',
   'Intro of /dev/couleurs'),

  ('design.preview.tone.a', 'fr', 'Première matière',
   'Pastille de la teinte A (indigo) sur /dev/couleurs'),
  ('design.preview.tone.a', 'en', 'First subject',
   'Chip of tone A (indigo) on /dev/couleurs'),

  ('design.preview.tone.b', 'fr', 'Deuxième matière',
   'Pastille de la teinte B (lilas) sur /dev/couleurs'),
  ('design.preview.tone.b', 'en', 'Second subject',
   'Chip of tone B (lilas) on /dev/couleurs'),

  ('design.preview.tone.c', 'fr', 'Troisième matière',
   'Pastille de la teinte C (or) sur /dev/couleurs'),
  ('design.preview.tone.c', 'en', 'Third subject',
   'Chip of tone C (gold) on /dev/couleurs'),

  ('design.preview.band.plain', 'fr', 'Bande crème',
   'Exemple de la bande crème de la page de vente, sur /dev/couleurs'),
  ('design.preview.band.plain', 'en', 'Cream band',
   'Sample of the landing page cream band, on /dev/couleurs'),

  ('design.preview.band.tint', 'fr', 'Bande lilas',
   'Exemple de la bande lilas de la page de vente, sur /dev/couleurs'),
  ('design.preview.band.tint', 'en', 'Lilas band',
   'Sample of the landing page lilas band, on /dev/couleurs'),

  ('design.preview.detail', 'fr', 'Mention secondaire, sur panneau lilas',
   'Exemple du panneau de mentions secondaires de la carte de formule'),
  ('design.preview.detail', 'en', 'Secondary note, on a lilas panel',
   'Sample of the secondary notes panel of the plan card'),

  ('design.preview.questions', 'fr', 'Trois décisions à prendre',
   'Titre de la liste des questions ouvertes sur /dev/couleurs'),
  ('design.preview.questions', 'en', 'Three decisions to make',
   'Title of the open questions list on /dev/couleurs'),

  ('design.preview.question.subject.title', 'fr', 'L''or pour une matière, ou une couleur de plus ?',
   'Question 1 de /dev/couleurs'),
  ('design.preview.question.subject.title', 'en', 'Gold for a subject, or one more colour?',
   'Question 1 of /dev/couleurs'),

  ('design.preview.question.subject.body', 'fr',
   'La troisième matière porte l''or, parce que c''est la seule couleur de la charte qui reste. Mais l''or dit déjà la réussite dans ce produit : les séries, les badges, les moments de félicitation. Si une matière le porte en permanence, il ne voudra plus rien dire ailleurs. Et une quatrième matière, le jour où vous l''ajoutez, recommencera le cycle : elle aura la couleur de la première.',
   'Question 1 de /dev/couleurs, le détail'),
  ('design.preview.question.subject.body', 'en',
   'The third subject carries gold, because it is the only charter colour left. But gold already means success in this product: streaks, badges, moments of praise. If a subject wears it permanently, it will mean nothing elsewhere. And a fourth subject, the day you add one, restarts the cycle: it gets the colour of the first.',
   'Question 1 of /dev/couleurs, the detail'),

  ('design.preview.question.dark.title', 'fr', 'Le mode sombre n''a qu''une seule teinte',
   'Question 2 de /dev/couleurs'),
  ('design.preview.question.dark.title', 'en', 'Dark mode has only one tint',
   'Question 2 of /dev/couleurs'),

  ('design.preview.question.dark.body', 'fr',
   'En clair, la bande crème et la bande lilas se distinguent nettement. En sombre, la charte ne propose qu''une surface teintée, et elle reste très proche du panneau sombre : l''alternance existe, mais elle se voit à peine. C''est exactement ce que les familles ont signalé. Une vraie bande violette en mode sombre demande une couleur qui n''est pas dans la charte.',
   'Question 2 de /dev/couleurs, le détail'),
  ('design.preview.question.dark.body', 'en',
   'In light mode the cream band and the lilas band are clearly different. In dark mode the charter offers only one tinted surface, and it stays very close to the dark panel: the alternation is there, but barely visible. That is exactly what families reported. A genuinely violet dark band needs a colour the charter does not have.',
   'Question 2 of /dev/couleurs, the detail'),

  ('design.preview.question.lilas.title', 'fr', 'Le lilas ne peut pas être une couleur de texte',
   'Question 3 de /dev/couleurs'),
  ('design.preview.question.lilas.title', 'en', 'Lilas cannot be a text colour',
   'Question 3 of /dev/couleurs'),

  ('design.preview.question.lilas.body', 'fr',
   'En mode clair, le lilas de la charte plafonne à 4,3 contre 1 sur une carte blanche, et le minimum pour du texte courant est de 4,5. Il est donc employé en fond, jamais en lettres. Un lilas légèrement plus foncé passerait la barre et pourrait habiller les mentions secondaires, les liens discrets, les intitulés. L''or, lui, tombe à 1,5 contre 1 : il restera un aplat quoi qu''il arrive.',
   'Question 3 de /dev/couleurs, le détail'),
  ('design.preview.question.lilas.body', 'en',
   'In light mode the charter lilas peaks at 4.3 to 1 on a white card, and the minimum for body text is 4.5. It is therefore used as a background, never as letters. A slightly darker lilas would clear the bar and could carry secondary notes, quiet links, labels. Gold drops to 1.5 to 1: it will stay a solid fill whatever happens.',
   'Question 3 of /dev/couleurs, the detail');
