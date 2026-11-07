-- Textes d'interface du durcissement de la simulation (audit de la phase 4).

insert into public.ui_strings (key, lang, value, context) values
  ('error.OL054', 'fr',
   'Les outils de simulation sont fermés sur cet environnement. Ils s''ouvrent par le réglage « simulation_enabled », et restent fermés en production : ils lisent le travail des enfants des comptes de test et déplacent leur horloge.',
   'OL054 : simulation fermée'),
  ('error.OL054', 'en',
   'The simulation tools are closed on this environment. They open through the "simulation_enabled" setting, and stay closed in production: they read the work of test-account children and move their clock.',
   'OL054: simulation closed'),

  ('error.OL055', 'fr',
   'Un compte de test doit porter une adresse dans un domaine réservé. C''est ce qui empêche de désigner une famille réelle comme compte de test — et donc d''écraser son code parental et de déplacer son heure.',
   'OL055 : adresse hors domaine réservé'),
  ('error.OL055', 'en',
   'A test account must use an address in a reserved domain. That is what prevents a real family from being turned into a test account — and its parental code overwritten, and its clock moved.',
   'OL055: address outside the reserved domain'),

  ('error.OL056', 'fr',
   'Ce compte n''est pas un compte neuf et vide. Un compte ne devient un compte de test que dans les dix minutes qui suivent sa création, et seulement s''il n''a ni enfant, ni consentement, ni abonnement.',
   'OL056 : compte déjà vivant'),
  ('error.OL056', 'en',
   'This account is not new and empty. An account only becomes a test account within ten minutes of its creation, and only if it has no child, no consent and no subscription.',
   'OL056: account already live'),

  ('admin.simulation.closed', 'fr',
   'Les outils de simulation sont fermés sur cet environnement. C''est le réglage attendu en production : ces outils déplacent l''horloge de comptes et rendent le travail des enfants. Pour les ouvrir sur une machine de développement ou une préversion, passer le réglage « simulation_enabled » à vrai.',
   'Explication'),
  ('admin.simulation.closed', 'en',
   'The simulation tools are closed on this environment. That is the expected setting in production: these tools move account clocks and return children''s work. To open them on a development machine or a preview, set "simulation_enabled" to true.',
   'Explanation'),

  ('admin.simulation.domains', 'fr',
   'Adresses acceptées : elles doivent finir par {domains}. Une adresse hors de ces domaines est refusée — c''est ce qui empêche de désigner une famille réelle.',
   'Aide'),
  ('admin.simulation.domains', 'en',
   'Accepted addresses: they must end with {domains}. An address outside these domains is refused — that is what prevents a real family from being designated.',
   'Hint')
on conflict (key, lang) do nothing;
