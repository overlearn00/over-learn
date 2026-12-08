-- ============================================================================
-- LES SIX TEXTES QUE L'APPLICATION iOS DEMANDE ET QUI N'EXISTAIENT PAS.
--
-- La phase I2 a câblé six clés sans les inventer, comme son brief l'exigeait :
-- l'écran appelle la clé, et le texte arrive de la base. Il n'y en avait aucun.
-- Le traducteur rend alors une CHAÎNE VIDE, pas la clé : trois écrans sont donc
-- partis muets sans que ça se voie en développant. D'où ces six lignes, semées
-- ici en brouillon plutôt qu'attendues d'Aïda — l'un des trous est une
-- infraction de licence (voir plus bas), et il ne pouvait pas attendre.
--
-- CE SONT DES BROUILLONS. Aïda les reformule depuis l'admin
-- (/admin/textes-interface), sans migration et sans déploiement : c'est tout
-- l'intérêt de `ui_strings`. Deux contraintes, en revanche, doivent survivre à
-- n'importe quelle reformulation, et c'est pour cela qu'elles sont écrites ici
-- et pas seulement dans une note :
--
--   1. `billing.ios.readOnly` NE PORTE NI LIEN, NI PRIX, NI BOUTON. La règle
--      3.1.1 de l'App Store interdit de renvoyer vers un paiement extérieur
--      pour un contenu utilisé dans l'application. Dire que l'abonnement se
--      gère sur le site est factuel et autorisé ; une URL, un montant ou un
--      bouton ferait refuser la soumission. L'achat dans l'application est la
--      phase I8.
--
--   2. LES TROIS CLÉS `licences.*` SONT UNE OBLIGATION, pas un confort. L'ADR
--      0052 a retenu quatre polices sous SIL Open Font License, et cette
--      licence demande que son texte voyage avec les fichiers. Un écran sans
--      titre ni chapeau est une infraction que personne ne remarque. L'intro
--      doit donc dire POURQUOI l'écran existe, sans jargon : un parent qui
--      tombe dessus ne doit pas croire à une panne.
--
-- INSERT SIMPLE, SANS `on conflict`. Si une de ces clés existe déjà, l'échec
-- est la bonne réponse : cela veut dire qu'Aïda l'a saisie, et c'est son texte
-- qui compte, pas celui-ci. Une migration ne réécrit jamais ce qu'elle a édité.
--
-- PAS DE LIGNE `en`. La langue par défaut est `fr` et une traduction manquante
-- retombe sur le français ; inventer un anglais que personne n'a relu serait
-- une seconde source de vérité pour rien.
-- ============================================================================

insert into public.ui_strings (key, lang, value, context) values

  ('licences.menu', 'fr', 'Licences des polices',
   'Réglages, la ligne qui mène à l''écran des licences'),

  ('licences.title', 'fr', 'Licences des polices',
   'Titre de l''écran des licences'),

  ('licences.intro', 'fr',
   'Les polices de l''application sont publiées sous licence libre SIL Open Font License. Leur texte est reproduit ici, comme la licence l''exige.',
   'Chapeau de l''écran des licences, sous le titre'),

  ('billing.ios.readOnly', 'fr',
   'L''abonnement se gère depuis le site, sur un ordinateur ou le navigateur du téléphone. Cet écran montre où en est le vôtre.',
   'Abonnement sur iOS, sous le statut — aucun lien, aucun prix, aucun bouton'),

  ('staff.onWeb.title', 'fr', 'Ce compte s''utilise sur le site',
   'Titre affiché quand un compte de l''équipe se connecte dans l''application famille'),

  ('staff.onWeb.body', 'fr',
   'L''administration d''Over''Learn n''existe pas dans l''application. Connectez-vous sur le site avec ce compte ; l''application est faite pour les comptes parents.',
   'Texte sous ce titre — le ton compte, ce n''est pas une erreur de la personne');
