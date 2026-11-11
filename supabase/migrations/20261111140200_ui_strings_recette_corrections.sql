-- ============================================================================
-- LES TEXTES DES CORRECTIONS DE LA RECETTE DU 11 NOVEMBRE 2026.
--
-- Quatre familles, une par défaut relevé :
--   1. la question SAUTÉE, quand un exercice disparaît au milieu d'une série
--      (n° 1) ;
--   2. la FENÊTRE DE PUBLICATION, enfin réglable depuis le formulaire (n° 11) ;
--   3. l'export des LEÇONS, qui n'avait pas de bouton (n° 6) ;
--   4. la formulation de « Code oublié », qui promettait un champ absent
--      (n° 24).
--
-- Le ton suit la charte : on dit ce qui s'est passé et quoi faire, jamais
-- « erreur ». Les apostrophes sont droites, comme tout le corpus.
-- ============================================================================

insert into public.ui_strings (key, lang, value, context) values

-- ====================================== 1. une question retirée en cours de route
-- Ni une erreur ni une faute de l'enfant : on le dit au passé et on avance.
-- « Cet exercice n'est pas disponible. » laissait croire à une panne, et
-- l'écran ne proposait que d'abandonner la série entière.
  ('practice.skipped', 'fr',
   'Cette question vient d''être retirée. On passe à la suivante.',
   'Message neutre, quand un exercice est dépublié pendant la série'),
  ('practice.skipped', 'en',
   'This question has just been withdrawn. Moving on to the next one.',
   'Neutral message, when an exercise is unpublished mid-series'),

-- ============================================= 2. la fenêtre de publication
-- Le champ existait en base depuis la phase 1 et n'était réglable nulle part :
-- préparer la rentrée demandait de publier à la main le jour J.
  ('admin.content.publishAt', 'fr', 'Publier à partir du',
   'Étiquette du champ de date de mise en ligne'),
  ('admin.content.publishAt', 'en', 'Publish from',
   'Label of the go-live date field'),

  ('admin.content.publishAt.hint', 'fr',
   'Laissez vide pour mettre en ligne dès que le statut passe à publié. Une date à venir garde l''élément invisible jusque-là, même publié. Heure de {zone}.',
   'Aide du champ de date de mise en ligne'),
  ('admin.content.publishAt.hint', 'en',
   'Leave empty to go live as soon as the status becomes published. A future date keeps the item hidden until then, even once published. Time zone: {zone}.',
   'Hint of the go-live date field'),

-- ================================================= 3. l'export des leçons
  ('admin.export.lesson', 'fr', 'Exporter les leçons', 'Lien'),
  ('admin.export.lesson', 'en', 'Export the lessons', 'Link');

-- ============================================ 4. « Code oublié » : la promesse
--
-- La phrase disait « saisissez le mot de passe du compte », et aucun champ de
-- mot de passe n'était affiché : c'est la FRAÎCHEUR de la connexion qui en
-- tient lieu, vérifiée dans le jeton signé (`auth_login_age_seconds`). Le
-- parent cherchait un champ qui n'existe pas.
--
-- Mis à jour SEULEMENT si la valeur est encore celle de la migration d'origine :
-- un texte déjà corrigé par Aïda ne se réécrit pas sous elle.
update public.ui_strings
   set value = 'Pour choisir un nouveau code sans connaître l''ancien, il faut une connexion récente au compte. C''est ce que votre enfant n''a pas.'
 where key = 'pin.reset.intro'
   and lang = 'fr'
   and value = 'Pour choisir un nouveau code sans connaître l''ancien, saisissez le mot de passe du compte. C''est ce que votre enfant n''a pas.';

update public.ui_strings
   set value = 'To choose a new code without knowing the old one, you need a recent sign-in to the account. That is what your child does not have.'
 where key = 'pin.reset.intro'
   and lang = 'en'
   and value = 'To choose a new code without knowing the old one, enter the account password. That is what your child does not have.';
