-- ============================================================================
-- LES MÊMES SIX LIGNES, MAIS REJOUABLES. ET POURQUOI CE FICHIER EN DOUBLE UN
-- AUTRE.
--
-- `20261207200000_ui_strings_i2_parent_app.sql` pose ces six clés en UNE SEULE
-- instruction, SANS `on conflict`. Son intention était bonne — ne jamais
-- écraser un texte saisi par Aïda — mais le moyen est trop grossier : une
-- seule clé déjà présente fait échouer l'instruction ENTIÈRE, donc annule les
-- cinq autres, dont les trois `licences.*` que l'OFL nous oblige à afficher.
-- Protéger le texte d'Aïda au prix d'une infraction de licence est le mauvais
-- échange.
--
-- `on conflict (key, lang) do nothing` obtient la MÊME protection — aucun texte
-- existant n'est réécrit — en restant rejouable. C'est la convention de la
-- maison : 24 des 34 migrations qui écrivent dans `ui_strings` l'emploient.
--
-- POURQUOI UN NOUVEAU FICHIER PLUTÔT QU'UNE CORRECTION DE L'ANCIEN. Le
-- précédent est DÉJÀ APPLIQUÉ sur la Recette. Le retoucher enfreindrait la
-- règle écrite du projet — une migration horodatée ne se modifie jamais après
-- coup — et désaccorderait son empreinte de l'historique distant, ce qui
-- demanderait un `supabase migration repair` avec le mot de passe de la base.
-- Le choix, ses deux remèdes et ce qu'ils coûtent : `docs/ios/i2-migration-idempotence.md`.
--
-- CE FICHIER NE FAIT RIEN SUR LA RECETTE : les six lignes y sont déjà, chaque
-- `insert` tombe sur son `do nothing`. Il existe pour les bases À VENIR —
-- celles qui porteraient déjà une de ces clés sans porter l'historique.
--
-- PAS DE LIGNE `en`, comme le premier : la langue par défaut est `fr` et une
-- traduction manquante retombe sur le français.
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
   'Texte sous ce titre — le ton compte, ce n''est pas une erreur de la personne')
on conflict (key, lang) do nothing;
