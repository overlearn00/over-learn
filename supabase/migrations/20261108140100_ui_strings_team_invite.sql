-- INVITER L'ÉQUIPE PAR COURRIEL, ET COMPTER LES LEÇONS SUPPRIMÉES.
--
-- 1. L'ÉQUIPE S'INVITE. Jusqu'ici, `/admin/equipe` ne savait que donner un rôle
--    à un compte DÉJÀ inscrit : « demandez à la personne de s'inscrire
--    d'abord ». Sur un site dont les inscriptions publiques sont fermées, cette
--    phrase décrivait une porte qui n'existe pas. L'écran envoie donc une
--    invitation ; la personne pose son mot de passe, puis inscrit son second
--    facteur. Son mot de passe ne nous regarde toujours pas : c'est le fond de
--    la règle, et il ne change pas.
--
--    Les textes qui disaient « la personne s'inscrit elle-même » sont réécrits
--    plutôt que doublés : deux phrases contradictoires dans la même table, et
--    c'est celle qu'Aïda ne relit pas qui s'affichera.
--
-- 2. LES LEÇONS ENTRENT DANS LE COMPTE RENDU de la suppression du contenu de
--    démonstration, puisque la fonction les emporte désormais (migration
--    précédente). Un compte rendu qui tait une table laisse croire que la table
--    est restée pleine.

insert into public.ui_strings (key, lang, value, context) values
  ('admin.team.invite', 'fr', 'Inviter un membre', 'Bouton et titre de section'),
  ('admin.team.invite', 'en', 'Invite a member', 'Button and section title'),

  ('admin.team.invite.explained', 'fr',
   'La personne reçoit un lien, choisit son mot de passe, puis inscrit son second facteur. Si elle a déjà un compte, elle reçoit seulement son rôle.',
   'Aide de la section d''invitation'),
  ('admin.team.invite.explained', 'en',
   'The person receives a link, chooses their own password, then enrols their second factor. If they already have an account, they simply receive the role.',
   'Invitation section hint'),

  ('admin.team.invited', 'fr', 'Invitation envoyée, et rôle attribué.', 'Confirmation'),
  ('admin.team.invited', 'en', 'Invitation sent, and role granted.', 'Confirmation')
on conflict (key, lang) do nothing;

-- ------------------------------------------------- textes réécrits
update public.ui_strings
   set value = 'On n''ouvre pas de compte à la place de quelqu''un : l''invitation envoie un lien, et la personne choisit son mot de passe. Il ne nous regarde pas.'
 where key = 'admin.team.intro' and lang = 'fr';
update public.ui_strings
   set value = 'We do not open an account on someone''s behalf: the invitation sends a link, and the person chooses their own password. It is none of our business.'
 where key = 'admin.team.intro' and lang = 'en';

update public.ui_strings
   set value = 'L''adresse professionnelle de la personne. Si elle a déjà un compte, aucun courriel ne part : elle reçoit seulement son rôle.'
 where key = 'admin.team.email.hint' and lang = 'fr';
update public.ui_strings
   set value = 'The person''s work address. If they already have an account, no email is sent: they simply receive the role.'
 where key = 'admin.team.email.hint' and lang = 'en';

update public.ui_strings
   set value = 'Contenu de démonstration supprimé : {exercises} exercice(s), {texts} texte(s), {lessons} leçon(s), {badges} badge(s).'
 where key = 'admin.simulation.demo.deleted' and lang = 'fr';
update public.ui_strings
   set value = 'Demonstration content deleted: {exercises} exercise(s), {texts} text(s), {lessons} lesson(s), {badges} badge(s).'
 where key = 'admin.simulation.demo.deleted' and lang = 'en';
