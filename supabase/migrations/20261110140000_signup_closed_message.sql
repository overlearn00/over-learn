-- ============================================================================
-- « LES INSCRIPTIONS OUVRENT BIENTÔT » — le message qui manquait.
--
-- Aïda a essayé de créer un compte depuis un téléphone pendant que
-- l'inscription publique était fermée côté Supabase. GoTrue a refusé avec
-- `signup_disabled`, code absent de notre table de traduction : l'écran a donc
-- affiché le repli, « L'opération n'a pas abouti. Réessayez. » — qui invite à
-- refaire exactement ce qui vient d'échouer, et qui ne peut pas réussir.
--
-- Un message de repli n'est pas neutre : il déguise une décision de produit en
-- panne. Ici, rien n'est cassé, l'inscription est fermée. Il fallait le dire,
-- et dire par où passer en attendant.
--
-- Une migration séparée plutôt qu'une ligne ajoutée à
-- 20261110090000_site_public.sql : ce fichier est déjà poussé et relu. Une
-- migration ne se modifie pas après coup — c'est la règle du projet, et elle
-- vaut surtout quand quelqu'un est en train de la lire.
-- ============================================================================
insert into public.ui_strings (key, lang, value, context) values
  ('auth.error.signUpClosed', 'fr',
   'Les inscriptions ouvrent bientôt. En attendant, essayez la démo.',
   'À valider par Aïda · refus de GoTrue quand l''inscription publique est fermée (signup_disabled)'),
  ('auth.error.signUpClosed', 'en',
   'Sign-ups open soon. In the meantime, try the demo.',
   'To be approved by Aida · GoTrue refusal when public sign-up is closed (signup_disabled)'),

  -- L'écran de connexion propose « Pas encore de compte ? En créer un ». Quand
  -- l'inscription est fermée, ce lien mène à une porte close : on propose la
  -- démonstration à la place.
  ('auth.signIn.tryDemo', 'fr', 'Pas encore de compte ? Essayez la démo',
   'À valider par Aïda · remplace « En créer un » quand l''inscription est fermée'),
  ('auth.signIn.tryDemo', 'en', 'No account yet? Try the demo',
   'To be approved by Aida · replaces "Create one" while sign-up is closed')
on conflict (key, lang) do nothing;
