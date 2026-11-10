-- ============================================================================
-- SITE PUBLIC (design v2, phase C) : les textes et les réglages.
--
-- Rien de cette migration n'est du code : c'est de la RÉDACTION, et elle vit
-- en base pour qu'Aïda puisse la corriger depuis `/admin/textes-interface`
-- sans qu'on redéploie. C'est la règle du projet appliquée à l'endroit où elle
-- compte le plus : la page d'accueil est le texte qui change le plus souvent.
--
-- TOUTE CETTE RÉDACTION EST PROVISOIRE. Chaque ligne porte « à valider par
-- Aïda » dans sa colonne `context` : c'est ce que l'écran d'administration
-- affiche à côté du champ, donc la mention est sous les yeux de la personne
-- qui relit, et non enterrée dans un commentaire de migration.
--
-- La matière vient de son propre pitch (`docs/sources/Pitch.docx`) pour la
-- section « établissements et collectivités », et de la charte v2 pour le ton :
-- vouvoiement avec les adultes, phrases courtes, rien d'inventé sur le produit.
-- ============================================================================

-- ------------------------------------------------------------------ réglages
--
-- Quatre réglages, et aucun n'est une règle de sécurité :
--
--  * `public_signup_open` décide du bouton corail de l'accueil. La VRAIE
--    fermeture de l'inscription est l'interrupteur du tableau de bord Supabase
--    (« Allow new users to sign up ») : une page qui cache un bouton n'empêche
--    personne d'appeler l'API. Les deux doivent être posés ensemble, et
--    `docs/environnements.md` le dit.
--    Valeur de départ : FAUX. Un projet neuf s'ouvre fermé ; la recette et le
--    développement l'ouvrent eux-mêmes (`supabase/seed.sql` pour le local).
--
--  * `demo_mode_enabled` ouvre la démonstration sans compte. C'est l'entrée du
--    public tant que l'inscription est fermée, donc il vaut VRAI.
--
--  * les deux derniers portent le tarif ANNONCÉ sur la page publique. Le tarif
--    PRÉLEVÉ, lui, reste celui de Stripe, et l'écran d'abonnement continue de
--    n'afficher aucun montant — c'est voulu, et c'est expliqué dans l'ADR 0042.
--    Un prix d'affichage et un prix de facturation sont deux objets différents :
--    le premier est une promesse commerciale qu'Aïda ajuste, le second est ce
--    qui part du compte bancaire d'un parent.
insert into public.app_settings (key, value, description, editor) values
  ('public_signup_open', 'false',
   'Le bouton « Créer un compte » apparaît sur le site public. Ne ferme PAS l''inscription à lui seul : la fermeture réelle est dans les réglages d''authentification du projet Supabase.',
   '{"kind": "bool"}'::jsonb),

  ('demo_mode_enabled', 'true',
   'La démonstration sans compte est accessible depuis le site public.',
   '{"kind": "bool"}'::jsonb),

  ('public_price_month_cents', '990',
   'Tarif ANNONCÉ sur le site public, en centimes et par mois. N''est pas le montant prélevé : celui-là vient de Stripe.',
   '{"kind": "int", "min": 0, "max": 100000}'::jsonb),

  ('public_price_currency', '"EUR"',
   'Devise du tarif annoncé.',
   '{"kind": "enum", "options": ["EUR"]}'::jsonb)
on conflict (key) do nothing;

-- --------------------------------------------------------------------- textes
insert into public.ui_strings (key, lang, value, context) values
  -- ======================================================== navigation du site
  ('site.nav.label', 'fr', 'Navigation du site',
   'À valider par Aïda · nom de la barre de navigation, lu par les lecteurs d''écran'),
  ('site.nav.label', 'en', 'Site navigation',
   'To be approved by Aida · accessible name of the site nav'),

  ('site.nav.how', 'fr', 'Comment ça marche', 'À valider par Aïda · entrée de navigation'),
  ('site.nav.how', 'en', 'How it works', 'To be approved by Aida · nav entry'),

  ('site.nav.parents', 'fr', 'Parents', 'À valider par Aïda · entrée de navigation'),
  ('site.nav.parents', 'en', 'Parents', 'To be approved by Aida · nav entry'),

  ('site.nav.schools', 'fr', 'Établissements', 'À valider par Aïda · entrée de navigation'),
  ('site.nav.schools', 'en', 'Schools', 'To be approved by Aida · nav entry'),

  ('site.nav.pricing', 'fr', 'Tarifs', 'À valider par Aïda · entrée de navigation'),
  ('site.nav.pricing', 'en', 'Pricing', 'To be approved by Aida · nav entry'),

  ('site.nav.signIn', 'fr', 'Connexion', 'À valider par Aïda · entrée de navigation'),
  ('site.nav.signIn', 'en', 'Sign in', 'To be approved by Aida · nav entry'),

  -- ============================================================ bandeau d'accueil
  ('site.cta.demo', 'fr', 'Essayer la démo',
   'À valider par Aïda · bouton principal quand l''inscription est fermée'),
  ('site.cta.demo', 'en', 'Try the demo',
   'To be approved by Aida · main button while sign-up is closed'),

  ('site.cta.demo.hint', 'fr', 'Sans compte, sans inscription.',
   'À valider par Aïda · précision sous le bouton de démonstration'),
  ('site.cta.demo.hint', 'en', 'No account, no sign-up.',
   'To be approved by Aida · note under the demo button'),

  ('site.hero.note', 'fr',
   'Hébergé en France. Aucune publicité, aucun traceur, aucune donnée revendue.',
   'À valider par Aïda · ligne de confiance sous les boutons du bandeau'),
  ('site.hero.note', 'en',
   'Hosted in France. No advertising, no trackers, no data resold.',
   'To be approved by Aida · trust line under the hero buttons'),

  ('site.hero.preview', 'fr', 'L''écran d''accueil d''un élève',
   'À valider par Aïda · légende du téléphone montré dans le bandeau'),
  ('site.hero.preview', 'en', 'A pupil''s home screen',
   'To be approved by Aida · caption of the phone frame in the hero'),

  -- ============================================================ comment ça marche
  ('site.how.title', 'fr', 'Comment ça marche', 'À valider par Aïda · titre de section'),
  ('site.how.title', 'en', 'How it works', 'To be approved by Aida · section title'),

  ('site.how.1.title', 'fr', 'La consigne, redite autrement',
   'À valider par Aïda · première étape'),
  ('site.how.1.title', 'en', 'The question, said another way',
   'To be approved by Aida · first step'),
  ('site.how.1.body', 'fr',
   'L''élève lit la question de son devoir, puis trois façons de la redire. Une seule dit vraiment la même chose.',
   'À valider par Aïda · première étape, texte'),
  ('site.how.1.body', 'en',
   'The pupil reads the question from their homework, then three ways of saying it again. Only one says the same thing.',
   'To be approved by Aida · first step, body'),

  ('site.how.2.title', 'fr', 'Choisir, c''est prouver qu''on a compris',
   'À valider par Aïda · deuxième étape'),
  ('site.how.2.title', 'en', 'Choosing proves they understood',
   'To be approved by Aida · second step'),
  ('site.how.2.body', 'fr',
   'Retrouver la bonne reformulation ne se devine pas et ne s''apprend pas par coeur : il faut avoir saisi ce qu''on demande.',
   'À valider par Aïda · deuxième étape, texte'),
  ('site.how.2.body', 'en',
   'Finding the right rewording cannot be guessed or learnt by heart: you have to have grasped what is being asked.',
   'To be approved by Aida · second step, body'),

  ('site.how.3.title', 'fr', 'L''explication arrive, juste ou faux',
   'À valider par Aïda · troisième étape'),
  ('site.how.3.title', 'en', 'The explanation comes either way',
   'To be approved by Aida · third step'),
  ('site.how.3.body', 'fr',
   'Elle s''affiche dans tous les cas, y compris quand la réponse est bonne. Une bonne réponse trouvée au hasard ne vaut rien tant qu''on ne sait pas pourquoi elle est bonne.',
   'À valider par Aïda · troisième étape, texte'),
  ('site.how.3.body', 'en',
   'It appears every time, including when the answer is right. A right answer found by chance is worth nothing until you know why it is right.',
   'To be approved by Aida · third step, body'),

  -- ======================================================== question de démonstration
  ('site.sample.title', 'fr', 'Essayez une question',
   'À valider par Aïda · titre de la question jouable sur la page d''accueil'),
  ('site.sample.title', 'en', 'Try a question',
   'To be approved by Aida · title of the playable question on the landing page'),

  ('site.sample.intro', 'fr',
   'Voici ce que voit un élève de quatrième. Trois façons de redire la même consigne : une seule dit vraiment la même chose.',
   'À valider par Aïda · introduction de la question jouable'),
  ('site.sample.intro', 'en',
   'Here is what a Year 9 pupil sees. Three ways of saying the same instruction: only one says the same thing.',
   'To be approved by Aida · intro of the playable question'),

  ('site.sample.prompt', 'fr',
   'Relevez deux arguments avancés par l''auteur, et dites sur quoi chacun s''appuie.',
   'À valider par Aïda · la consigne de devoir montrée en exemple'),
  ('site.sample.prompt', 'en',
   'Identify two arguments the author puts forward, and say what each one rests on.',
   'To be approved by Aida · the homework instruction shown as an example'),

  ('site.sample.choice.a', 'fr',
   'Citez deux idées défendues par l''auteur, et pour chacune, ce qui la justifie.',
   'À valider par Aïda · la BONNE reformulation'),
  ('site.sample.choice.a', 'en',
   'Name two ideas the author defends, and for each one, what backs it up.',
   'To be approved by Aida · the CORRECT rewording'),

  ('site.sample.choice.b', 'fr', 'Résumez en deux phrases le texte de l''auteur.',
   'À valider par Aïda · reformulation fausse : résumer n''est pas relever'),
  ('site.sample.choice.b', 'en', 'Sum up the author''s text in two sentences.',
   'To be approved by Aida · wrong rewording: summing up is not identifying'),

  ('site.sample.choice.c', 'fr',
   'Donnez votre avis sur les deux arguments de l''auteur.',
   'À valider par Aïda · reformulation fausse : on demande l''appui de l''auteur, pas le sien'),
  ('site.sample.choice.c', 'en',
   'Give your opinion on the author''s two arguments.',
   'To be approved by Aida · wrong rewording: the author''s grounds are asked for, not yours'),

  ('site.sample.explanation', 'fr',
   '« Relever » n''est pas « résumer » : on cherche deux idées précises, pas l''ensemble du texte. Et « sur quoi chacun s''appuie » demande la justification de l''auteur, pas la vôtre.',
   'À valider par Aïda · explication affichée après la réponse'),
  ('site.sample.explanation', 'en',
   '"Identify" is not "sum up": two precise ideas are wanted, not the whole text. And "what each one rests on" asks for the author''s grounds, not yours.',
   'To be approved by Aida · explanation shown after the answer'),

  ('site.sample.again', 'fr', 'Réessayer',
   'À valider par Aïda · bouton qui remet la question à zéro'),
  ('site.sample.again', 'en', 'Try again',
   'To be approved by Aida · button that resets the question'),

  ('site.sample.note', 'fr', 'Démonstration : rien n''est enregistré.',
   'À valider par Aïda · mention sous la question jouable'),
  ('site.sample.note', 'en', 'A demonstration: nothing is recorded.',
   'To be approved by Aida · note under the playable question'),

  -- ================================================================== parents
  ('site.parents.title', 'fr', 'Pour les parents', 'À valider par Aïda · titre de section'),
  ('site.parents.title', 'en', 'For parents', 'To be approved by Aida · section title'),

  ('site.parents.body', 'fr',
   'Un compte pour vous, un profil par enfant. Vous choisissez le niveau, vous suivez la progression, et l''enfant n''a ni adresse électronique ni mot de passe à retenir.',
   'À valider par Aïda · texte de la section parents'),
  ('site.parents.body', 'en',
   'One account for you, one profile per child. You pick the school level, you follow the progress, and your child has no email address and no password to remember.',
   'To be approved by Aida · parents section body'),

  ('site.parents.1', 'fr',
   'De votre enfant, nous enregistrons son prénom et son niveau scolaire. Rien d''autre.',
   'À valider par Aïda · promesse parent n° 1'),
  ('site.parents.1', 'en',
   'Of your child, we record their first name and school level. Nothing else.',
   'To be approved by Aida · parent promise 1'),

  ('site.parents.2', 'fr',
   'Un code parental sépare l''espace de l''enfant du vôtre, sur le même appareil.',
   'À valider par Aïda · promesse parent n° 2'),
  ('site.parents.2', 'en',
   'A parental code keeps your child''s space apart from yours, on the same device.',
   'To be approved by Aida · parent promise 2'),

  ('site.parents.3', 'fr',
   'Vous voyez ce qui est acquis et ce qui reste à revoir, jamais réponse par réponse : un enfant qui se sait relu n''ose plus se tromper.',
   'À valider par Aïda · promesse parent n° 3'),
  ('site.parents.3', 'en',
   'You see what is mastered and what needs revisiting, never answer by answer: a child who knows they are being read stops daring to be wrong.',
   'To be approved by Aida · parent promise 3'),

  -- ============================================== établissements et collectivités
  ('site.schools.title', 'fr', 'Établissements et collectivités',
   'À valider par Aïda · titre de section'),
  ('site.schools.title', 'en', 'Schools and local authorities',
   'To be approved by Aida · section title'),

  ('site.schools.intro', 'fr',
   'Over''learn se place à côté du programme, pas à sa place : un appui en dehors des heures de classe, pour les élèves qui décrochent faute d''avoir compris la consigne.',
   'À valider par Aïda · introduction de la section établissements'),
  ('site.schools.intro', 'en',
   'Over''learn sits beside the curriculum, not in its place: support outside class hours, for pupils who fall behind because they did not understand what was asked.',
   'To be approved by Aida · schools section intro'),

  ('site.schools.schools.title', 'fr', 'Écoles, collèges, lycées',
   'À valider par Aïda · public n° 1'),
  ('site.schools.schools.title', 'en', 'Primary and secondary schools',
   'To be approved by Aida · audience 1'),
  ('site.schools.schools.body', 'fr',
   'Un soutien accessible hors des heures de classe. Le test de positionnement repère tôt les notions qui bloquent, et les enseignants volontaires peuvent intervenir comme tuteurs.',
   'À valider par Aïda · public n° 1, texte'),
  ('site.schools.schools.body', 'en',
   'Support available outside class hours. The placement test spots sticking points early, and willing teachers can take part as tutors.',
   'To be approved by Aida · audience 1, body'),

  ('site.schools.region.title', 'fr', 'Conseils régionaux',
   'À valider par Aïda · public n° 2'),
  ('site.schools.region.title', 'en', 'Regional councils',
   'To be approved by Aida · audience 2'),
  ('site.schools.region.body', 'fr',
   'Un levier d''égalité des chances : un tarif accessible, l''accessibilité dys prévue dès la conception, et une progression mesurable.',
   'À valider par Aïda · public n° 2, texte'),
  ('site.schools.region.body', 'en',
   'A lever for equal opportunity: an affordable price, dyslexia accessibility designed in from the start, and measurable progress.',
   'To be approved by Aida · audience 2, body'),

  ('site.schools.mission.title', 'fr', 'Missions locales',
   'À valider par Aïda · public n° 3'),
  ('site.schools.mission.title', 'en', 'Youth employment services',
   'To be approved by Aida · audience 3'),
  ('site.schools.mission.body', 'fr',
   'Une remise à niveau pour les 16-25 ans en insertion, dans un format qui ne renvoie pas à l''échec scolaire. Utile aussi pour préparer le baccalauréat à l''âge adulte.',
   'À valider par Aïda · public n° 3, texte'),
  ('site.schools.mission.body', 'en',
   'Catch-up for 16-to-25-year-olds in training, in a format that does not send them back to school failure. Useful too for sitting the baccalauréat as an adult.',
   'To be approved by Aida · audience 3, body'),

  ('site.schools.university.title', 'fr', 'Universités', 'À valider par Aïda · public n° 4'),
  ('site.schools.university.title', 'en', 'Universities', 'To be approved by Aida · audience 4'),
  ('site.schools.university.body', 'fr',
   'Un appui méthodologique en premier cycle, là où l''échec est le plus fort. Les services étudiants peuvent proposer des missions de tutorat.',
   'À valider par Aïda · public n° 4, texte'),
  ('site.schools.university.body', 'en',
   'Study-method support in the first two years, where failure rates are highest. Student services can offer tutoring work.',
   'To be approved by Aida · audience 4, body'),

  ('site.schools.social.title', 'fr', 'Associations et foyers',
   'À valider par Aïda · public n° 5'),
  ('site.schools.social.title', 'en', 'Charities and residential homes',
   'To be approved by Aida · audience 5'),
  ('site.schools.social.body', 'fr',
   'Un outil pour des jeunes dont la difficulté scolaire tient d''abord au contexte. Avatar représentatif, aucun jugement : le format compte autant que le contenu.',
   'À valider par Aïda · public n° 5, texte'),
  ('site.schools.social.body', 'en',
   'A tool for young people whose school difficulties start with their circumstances. A representative avatar, no judgement: the format matters as much as the content.',
   'To be approved by Aida · audience 5, body'),

  ('site.schools.cta', 'fr', 'Voir la page établissements',
   'À valider par Aïda · lien vers /etablissements'),
  ('site.schools.cta', 'en', 'See the schools page',
   'To be approved by Aida · link to /etablissements'),

  -- =================================================================== tarifs
  ('site.pricing.title', 'fr', 'Tarifs', 'À valider par Aïda · titre de section'),
  ('site.pricing.title', 'en', 'Pricing', 'To be approved by Aida · section title'),

  ('site.pricing.intro', 'fr', 'Un seul abonnement, par famille. Pas d''option, pas de palier.',
   'À valider par Aïda · introduction des tarifs'),
  ('site.pricing.intro', 'en', 'One subscription, per family. No add-ons, no tiers.',
   'To be approved by Aida · pricing intro'),

  ('site.pricing.month', 'fr', '{price} par mois',
   'À valider par Aïda · le montant annoncé ; {price} est mis en forme selon la langue'),
  ('site.pricing.month', 'en', '{price} a month',
   'To be approved by Aida · the announced amount; {price} is formatted by locale'),

  ('site.pricing.trial', 'fr', '{days} jours d''essai, sans carte bancaire.',
   'À valider par Aïda · durée d''essai, lue dans les réglages'),
  ('site.pricing.trial', 'en', '{days} days'' trial, no card needed.',
   'To be approved by Aida · trial length, read from settings'),

  ('site.pricing.note', 'fr',
   'Résiliable à tout moment. Droit de rétractation de quatorze jours, remboursement intégral sur demande.',
   'À valider par Aïda · mentions sous le tarif'),
  ('site.pricing.note', 'en',
   'Cancel at any time. Fourteen-day right of withdrawal, full refund on request.',
   'To be approved by Aida · small print under the price'),

  ('site.pricing.soon', 'fr',
   'Le paiement n''est pas encore ouvert : pendant la période de test, l''accès est gratuit.',
   'À valider par Aïda · affiché tant que Stripe n''est pas branché'),
  ('site.pricing.soon', 'en',
   'Payment is not open yet: access is free during the test period.',
   'To be approved by Aida · shown while Stripe is not connected'),

  -- ====================================================== questions fréquentes
  ('site.faq.title', 'fr', 'Questions fréquentes', 'À valider par Aïda · titre de section'),
  ('site.faq.title', 'en', 'Frequently asked questions',
   'To be approved by Aida · section title'),

  ('site.faq.1.q', 'fr', 'À partir de quel âge ?', 'À valider par Aïda · question 1'),
  ('site.faq.1.q', 'en', 'From what age?', 'To be approved by Aida · question 1'),
  ('site.faq.1.a', 'fr',
   'Du CP à la Terminale. Les exercices et les textes sont rangés par niveau, et le niveau se change à tout moment depuis l''espace parent.',
   'À valider par Aïda · réponse 1'),
  ('site.faq.1.a', 'en',
   'From the first year of primary to the last year of secondary. Exercises and texts are sorted by level, and the level can be changed at any time from the parent area.',
   'To be approved by Aida · answer 1'),

  ('site.faq.2.q', 'fr', 'Mon enfant a-t-il son propre compte ?',
   'À valider par Aïda · question 2'),
  ('site.faq.2.q', 'en', 'Does my child have their own account?',
   'To be approved by Aida · question 2'),
  ('site.faq.2.a', 'fr',
   'Non. Le compte est le vôtre ; votre enfant a un profil à l''intérieur. Il n''a ni adresse électronique ni mot de passe, et ne peut rien acheter.',
   'À valider par Aïda · réponse 2'),
  ('site.faq.2.a', 'en',
   'No. The account is yours; your child has a profile inside it. They have no email address, no password, and cannot buy anything.',
   'To be approved by Aida · answer 2'),

  ('site.faq.3.q', 'fr', 'Quelles données sont enregistrées sur mon enfant ?',
   'À valider par Aïda · question 3'),
  ('site.faq.3.q', 'en', 'What data do you record about my child?',
   'To be approved by Aida · question 3'),
  ('site.faq.3.a', 'fr',
   'Son prénom, son niveau scolaire, et ce qu''il répond aux exercices. Rien d''autre. Aucun traceur, aucune publicité, aucun partage avec un tiers.',
   'À valider par Aïda · réponse 3'),
  ('site.faq.3.a', 'en',
   'Their first name, their school level, and what they answer. Nothing else. No trackers, no advertising, nothing shared with a third party.',
   'To be approved by Aida · answer 3'),

  ('site.faq.4.q', 'fr', 'En quoi est-ce adapté à un élève dyslexique ?',
   'À valider par Aïda · question 4'),
  ('site.faq.4.q', 'en', 'How does this suit a dyslexic pupil?',
   'To be approved by Aida · question 4'),
  ('site.faq.4.a', 'fr',
   'Taille du texte réglable, police pensée pour la lecture, fond jamais blanc pur, interligne large, lecture à voix haute. Ces réglages sont dans l''application, pas dans une option cachée.',
   'À valider par Aïda · réponse 4'),
  ('site.faq.4.a', 'en',
   'Adjustable text size, a typeface designed for reading, a background that is never pure white, generous line spacing, read-aloud. These settings are in the app, not buried in an option.',
   'To be approved by Aida · answer 4'),

  ('site.faq.5.q', 'fr', 'Est-ce que cela remplace un professeur ?',
   'À valider par Aïda · question 5'),
  ('site.faq.5.q', 'en', 'Does this replace a teacher?',
   'To be approved by Aida · question 5'),
  ('site.faq.5.a', 'fr',
   'Non. L''application vérifie qu''une consigne est comprise et explique pourquoi une réponse est juste. Un accompagnement par de vrais tuteurs est prévu ; il n''est pas encore ouvert.',
   'À valider par Aïda · réponse 5'),
  ('site.faq.5.a', 'en',
   'No. The app checks that an instruction has been understood and explains why an answer is right. Support from real tutors is planned; it is not open yet.',
   'To be approved by Aida · answer 5'),

  ('site.faq.6.q', 'fr', 'Puis-je supprimer le compte ?', 'À valider par Aïda · question 6'),
  ('site.faq.6.q', 'en', 'Can I delete the account?', 'To be approved by Aida · question 6'),
  ('site.faq.6.a', 'fr',
   'Oui, depuis les réglages. Tout est effacé : le compte, les profils de vos enfants et leur progression. C''est immédiat et définitif.',
   'À valider par Aïda · réponse 6'),
  ('site.faq.6.a', 'en',
   'Yes, from the settings. Everything is erased: the account, your children''s profiles and their progress. It is immediate and final.',
   'To be approved by Aida · answer 6'),

  -- =================================================================== pied de page
  ('site.footer.tagline', 'fr', 'Comprendre avant de retenir.',
   'À valider par Aïda · phrase du pied de page'),
  ('site.footer.tagline', 'en', 'Understanding before memorising.',
   'To be approved by Aida · footer line'),

  ('site.footer.label', 'fr', 'Pied de page',
   'À valider par Aïda · nom du pied de page, lu par les lecteurs d''écran'),
  ('site.footer.label', 'en', 'Footer',
   'To be approved by Aida · accessible name of the footer'),

  -- ================================================ panneau des écrans de connexion
  ('site.auth.panel.body', 'fr',
   'Un compte pour le parent, un profil par enfant. L''enfant ne saisit jamais d''adresse ni de mot de passe.',
   'À valider par Aïda · panneau de marque à côté des formulaires de connexion'),
  ('site.auth.panel.body', 'en',
   'One account for the parent, one profile per child. The child never types an address or a password.',
   'To be approved by Aida · brand panel beside the sign-in forms'),

  -- ======================================================= page /etablissements
  ('schools.page.title', 'fr', 'Over''learn pour les établissements et les collectivités',
   'À valider par Aïda · titre de la page /etablissements'),
  ('schools.page.title', 'en', 'Over''learn for schools and local authorities',
   'To be approved by Aida · title of the /etablissements page'),

  ('schools.page.intro', 'fr',
   'Beaucoup d''élèves décrochent non par manque d''effort, mais parce qu''ils ne comprennent pas ce qu''on leur demande — et n''osent pas toujours le dire. Over''learn travaille ce point précis, en dehors des heures de classe.',
   'À valider par Aïda · constat en tête de la page établissements'),
  ('schools.page.intro', 'en',
   'Many pupils fall behind not for want of effort, but because they do not understand what is being asked of them — and do not always dare to say so. Over''learn works on exactly that, outside class hours.',
   'To be approved by Aida · opening statement of the schools page'),

  ('schools.page.how.title', 'fr', 'Travailler ensemble',
   'À valider par Aïda · titre de la section « comment »'),
  ('schools.page.how.title', 'en', 'Working together',
   'To be approved by Aida · title of the "how" section'),

  ('schools.page.how.body', 'fr',
   'Trois formes possibles, de la plus légère à la plus engageante : une recommandation aux familles, une mise à disposition pour un groupe d''élèves, ou une convention avec un suivi de progression partagé. Les modalités se discutent au cas par cas.',
   'À valider par Aïda · texte de la section « comment »'),
  ('schools.page.how.body', 'en',
   'Three possible shapes, from the lightest to the most committing: a recommendation to families, access for a group of pupils, or an agreement with shared progress reporting. The terms are discussed case by case.',
   'To be approved by Aida · body of the "how" section'),

  ('schools.page.contact.title', 'fr', 'Nous en parler',
   'À valider par Aïda · titre de la section de contact'),
  ('schools.page.contact.title', 'en', 'Get in touch',
   'To be approved by Aida · title of the contact section'),

  ('schools.page.contact.body', 'fr',
   'L''adresse de contact n''est pas encore ouverte. En attendant, la démonstration donne une idée juste du produit en cinq minutes, sans compte.',
   'À valider par Aïda · à remplacer par une vraie adresse dès qu''elle existe'),
  ('schools.page.contact.body', 'en',
   'The contact address is not open yet. In the meantime, the demo gives a fair idea of the product in five minutes, with no account.',
   'To be approved by Aida · to be replaced by a real address once one exists'),

  -- ============================================================= démonstration
  ('demo.badge', 'fr', 'Démo',
   'À valider par Aïda · pastille affichée en permanence pendant la démonstration'),
  ('demo.badge', 'en', 'Demo',
   'To be approved by Aida · chip shown throughout the demonstration'),

  ('demo.title', 'fr', 'La démonstration', 'À valider par Aïda · titre de la démonstration'),
  ('demo.title', 'en', 'The demonstration', 'To be approved by Aida · demo title'),

  -- Le prénom de l'élève de la démonstration est un TEXTE, pas une donnée :
  -- aucun enfant n'existe derrière, et il doit se traduire comme le reste.
  ('demo.child.name', 'fr', 'Lina', 'À valider par Aïda · prénom de l''élève fictive de la démo'),
  ('demo.child.name', 'en', 'Lina', 'To be approved by Aida · first name of the demo''s fictional pupil'),

  ('demo.child.level', 'fr', 'Quatrième',
   'À valider par Aïda · niveau de l''élève fictive de la démo'),
  ('demo.child.level', 'en', 'Year 9',
   'To be approved by Aida · school level of the demo''s fictional pupil'),

  -- Le texte de lecture de la démonstration est un FIGURANT : il ne vient pas
  -- de la bibliothèque, pour qu'une suppression de contenu ne vide jamais la
  -- démonstration, et pour que la page publique ne dépende d'aucune donnée.
  ('demo.reading.title', 'fr', 'Les courses de la semaine',
   'À valider par Aïda · titre du texte de lecture de la démonstration'),
  ('demo.reading.title', 'en', 'The weekly shopping',
   'To be approved by Aida · title of the demo reading'),

  ('demo.reading.body', 'fr',
   'Samedi matin, Lina part faire les courses avec trente euros. Elle doit acheter de quoi préparer les repas de la semaine sans dépasser son budget.

Au rayon des pâtes, le calcul change. Le grand paquet coûte presque deux fois le prix du petit, mais il contient trois fois plus. Lina compare les prix au kilo, écrits en tout petit sous l''étiquette, et comprend que le grand paquet revient moins cher à chaque repas.

À la caisse, il lui reste quatre euros. Elle repense aux fraises. Elle pourrait les prendre, mais il faudrait alors renoncer au fromage prévu pour mardi. Elle garde les quatre euros : la semaine n''est pas finie, et un imprévu coûte toujours quelque chose.',
   'À valider par Aïda · texte de lecture de la démonstration, trois paragraphes'),
  ('demo.reading.body', 'en',
   'On Saturday morning, Lina goes shopping with thirty euros. She has to buy enough to cook for the week without going over budget.

In the pasta aisle the sums change. The large pack costs almost twice the price of the small one, but it holds three times as much. Lina compares the price per kilo, printed very small under the label, and works out that the large pack costs less per meal.

At the till she has four euros left. She thinks about the strawberries again. She could buy them, but then she would have to give up the cheese planned for Tuesday. She keeps the four euros: the week is not over, and the unexpected always costs something.',
   'To be approved by Aida · demo reading, three paragraphs'),

  ('demo.intro', 'fr',
   'Vous voyez ce que voit un élève de quatrième : son accueil, un exercice avec son explication, et une lecture. Aucun compte n''est créé.',
   'À valider par Aïda · introduction de la démonstration'),
  ('demo.intro', 'en',
   'You see what a Year 9 pupil sees: their home screen, an exercise with its explanation, and a reading. No account is created.',
   'To be approved by Aida · demo intro'),

  ('demo.note', 'fr', 'Rien de ce que vous faites ici n''est enregistré.',
   'À valider par Aïda · mention permanente de la démonstration'),
  ('demo.note', 'en', 'Nothing you do here is recorded.',
   'To be approved by Aida · permanent note during the demo'),

  ('demo.home', 'fr', 'L''accueil de l''élève', 'À valider par Aïda · étape 1 de la démo'),
  ('demo.home', 'en', 'The pupil''s home', 'To be approved by Aida · demo step 1'),

  ('demo.exercise', 'fr', 'Un exercice', 'À valider par Aïda · étape 2 de la démo'),
  ('demo.exercise', 'en', 'An exercise', 'To be approved by Aida · demo step 2'),

  ('demo.reading', 'fr', 'Une lecture', 'À valider par Aïda · étape 3 de la démo'),
  ('demo.reading', 'en', 'A reading', 'To be approved by Aida · demo step 3'),

  ('demo.exit', 'fr', 'Quitter la démo', 'À valider par Aïda · sortie de la démonstration'),
  ('demo.exit', 'en', 'Leave the demo', 'To be approved by Aida · leaving the demo'),

  ('demo.closed', 'fr', 'La démonstration est fermée pour le moment.',
   'À valider par Aïda · affiché quand le réglage demo_mode_enabled est à faux'),
  ('demo.closed', 'en', 'The demonstration is closed for now.',
   'To be approved by Aida · shown when demo_mode_enabled is false'),

  ('signup.closed.title', 'fr', 'Les inscriptions ne sont pas encore ouvertes',
   'À valider par Aïda · titre de /inscription quand public_signup_open est à faux'),
  ('signup.closed.title', 'en', 'Sign-ups are not open yet',
   'To be approved by Aida · title of /inscription while public_signup_open is false'),

  ('signup.closed.body', 'fr',
   'Over''learn est en préparation. La démonstration est ouverte à tous, et les familles qui participent aux tests reçoivent une invitation.',
   'À valider par Aïda · texte de /inscription quand les inscriptions sont fermées'),
  ('signup.closed.body', 'en',
   'Over''learn is still in preparation. The demonstration is open to everyone, and families taking part in the tests receive an invitation.',
   'To be approved by Aida · body of /inscription while sign-ups are closed')
on conflict (key, lang) do nothing;
