-- LIBELLÉ COURT D'UNE MATIÈRE (relecture de la design v1).
--
-- LE DÉFAUT. Les trois boutons « Mes matières » de la maquette portent
-- « Français », « Anglais », « Maths ». Le produit, lui, n'a qu'un libellé par
-- matière — « Mathématiques » — et à 375 px, trois boutons de même largeur ne
-- peuvent pas le contenir. La design v1 s'en sortait par une césure :
-- « Mathéma-tiques ». Ça tient, mais ça se lit mal, et surtout ça ne règle rien
-- pour la matière suivante.
--
-- LA CORRECTION. Une matière porte DEUX libellés : le complet, qui sert partout
-- où la place existe (administration, filtres de liste, étiquettes), et le
-- court, qui sert aux boutons compacts. Le court est FACULTATIF : sans lui, le
-- complet s'affiche, et rien ne casse.
--
-- Pourquoi une colonne et non une clé `ui_strings` : une matière est une ligne
-- de référentiel. Son nom court lui appartient, comme son nom long et son
-- ordre d'affichage. Le poser ailleurs obligerait à tenir deux listes à jour.
--
-- Traduisible comme tout champ de libellé : JSONB par langue, français
-- obligatoire DÈS QU'IL EXISTE — un libellé court anglais sans repli français
-- afficherait un blanc à un enfant francophone.

alter table public.subjects
  add column short_label jsonb;

alter table public.subjects
  add constraint subjects_short_label_has_fr
  check (short_label is null or public.has_fr(short_label));

comment on column public.subjects.short_label is
  'Libellé court, pour les boutons compacts (« Maths »). NULL = on affiche le libellé complet.';

-- Les trois matières du produit. « Maths » est le seul vrai raccourci ; les
-- deux autres sont renseignés quand même, pour que l'écran d'administration
-- montre un exemple rempli plutôt qu'un champ vide à deviner.
update public.subjects set short_label = '{"fr":"Français","en":"French"}' where code = 'francais';
update public.subjects set short_label = '{"fr":"Anglais","en":"English"}' where code = 'anglais';
update public.subjects set short_label = '{"fr":"Maths","en":"Maths"}' where code = 'maths';

-- ============================================ textes de l'écran des matières
insert into public.ui_strings (key, lang, value, context) values
  ('admin.nav.subjects', 'fr', 'Matières', 'Navigation de l''administration'),
  ('admin.nav.subjects', 'en', 'Subjects', 'Admin navigation'),
  ('admin.subjects.title', 'fr', 'Matières', 'Titre de l''écran des matières'),
  ('admin.subjects.title', 'en', 'Subjects', 'Subjects screen title'),
  ('admin.subjects.intro', 'fr',
   'Trois matières au MVP. Le libellé court sert aux boutons étroits de l''écran de l''élève ; laissé vide, c''est le libellé complet qui s''affiche.',
   'Explication de l''écran des matières'),
  ('admin.subjects.intro', 'en',
   'Three subjects in the MVP. The short label is used on the narrow buttons of the pupil''s screen; left empty, the full label is shown.',
   'Subjects screen explanation'),
  ('admin.subject.label', 'fr', 'Libellé', 'Champ de la matière'),
  ('admin.subject.label', 'en', 'Label', 'Subject field'),
  ('admin.subject.shortLabel', 'fr', 'Libellé court', 'Champ de la matière'),
  ('admin.subject.shortLabel', 'en', 'Short label', 'Subject field'),
  ('admin.subject.shortLabel.hint', 'fr',
   'Pour les boutons étroits : « Maths » plutôt que « Mathématiques ». Vide = le libellé complet.',
   'Aide du champ'),
  ('admin.subject.shortLabel.hint', 'en',
   'For narrow buttons: "Maths" rather than "Mathematics". Empty = the full label.',
   'Field hint'),
  ('admin.subject.order', 'fr', 'Ordre d''affichage', 'Champ de la matière'),
  ('admin.subject.order', 'en', 'Display order', 'Subject field'),
  ('admin.subject.active', 'fr', 'Proposée aux élèves', 'Champ de la matière'),
  ('admin.subject.active', 'en', 'Offered to pupils', 'Subject field')
on conflict (key, lang) do nothing;
