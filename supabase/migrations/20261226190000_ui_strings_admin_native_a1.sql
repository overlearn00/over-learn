-- =============================================================================
-- ADMINISTRATION NATIVE, LOT A1 : LES TROIS PHRASES QUI MANQUAIENT
--
-- L'administration existe désormais dans les applications iPhone et Android
-- (ADR 0092). Les écrans du lot A1 — second facteur, menu, tableau de bord —
-- réemploient les clés `admin.*` du site : même écran, même phrase. Trois
-- situations n'existent que dans une application, et n'avaient donc pas de
-- texte :
--
--   1. une entrée du menu dont l'écran arrive avec un lot suivant. Un bouton
--      mort serait un mensonge ; la phrase dit ce qu'il en est ;
--   2. et 3. la clé du second facteur se COPIE d'un geste vers l'application
--      d'authentification, qui est le plus souvent sur le même téléphone. Sur
--      le site, on la recopie depuis un autre appareil : pas de bouton.
--
-- `on conflict do nothing` : une phrase déjà corrigée par Aïda n'est jamais
-- écrasée par une migration.
-- =============================================================================

insert into public.ui_strings (key, lang, value, context)
values
  ('admin.nav.notYet', 'fr', 'Pas encore dans l''application',
   'Administration dans l''application, sous une entrée du menu dont l''écran n''est pas encore construit'),
  ('admin.nav.notYet', 'en', 'Not in the app yet',
   'Administration in the app, under a menu entry whose screen is not built yet'),

  ('admin.mfa.enroll.copy', 'fr', 'Copier la clé',
   'Second facteur dans l''application, bouton sous la clé affichée une seule fois'),
  ('admin.mfa.enroll.copy', 'en', 'Copy the key',
   'Second factor in the app, button under the key that is shown only once'),

  ('admin.mfa.enroll.copied', 'fr', 'Clé copiée. Collez-la dans votre application d''authentification.',
   'Second facteur dans l''application, confirmation après le bouton de copie'),
  ('admin.mfa.enroll.copied', 'en', 'Key copied. Paste it into your authenticator app.',
   'Second factor in the app, confirmation after the copy button')
on conflict (key, lang) do nothing;
