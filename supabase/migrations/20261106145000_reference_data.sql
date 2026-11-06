-- Données de RÉFÉRENCE : langues, niveaux, matières.
--
-- Pourquoi elles quittent le seed. Le seed ne part pas en production : il
-- contient des comptes de démonstration. Or sans langue, la table `ui_strings`
-- n'accepte aucune ligne (clé étrangère `lang`), et sans niveau scolaire aucun
-- profil enfant ne peut être créé. Une base distante montée à partir des seules
-- migrations était donc inutilisable. Ces lignes sont le socle, pas de la démo.
--
-- Ce ne sont que des VALEURS INITIALES : ouvrir ou fermer un niveau, ajouter une
-- matière ou activer l'arabe reste un UPDATE depuis l'administration, sans
-- migration. `on conflict do nothing` garantit qu'un rejeu n'écrase pas un
-- libellé corrigé à la main.

insert into public.languages (code, label, is_rtl, is_active, sort_order) values
  ('fr', '{"fr":"Français","en":"French"}', false, true, 1),
  ('en', '{"fr":"Anglais","en":"English"}', false, true, 2),
  -- Prévu, pas encore proposé : la colonne is_rtl existe pour que le code
  -- passe par getDirection() au lieu de supposer « de gauche à droite ».
  ('ar', '{"fr":"Arabe","en":"Arabic"}', true, false, 3)
on conflict (code) do nothing;

insert into public.subjects (code, label, is_active, sort_order) values
  ('francais', '{"fr":"Français","en":"French"}', true, 1),
  ('anglais', '{"fr":"Anglais","en":"English"}', true, 2),
  ('maths', '{"fr":"Mathématiques","en":"Mathematics"}', true, 3)
on conflict (code) do nothing;

-- CP -> Terminale, tous actifs. Document de référence : le Pitch.
insert into public.school_levels (code, label, cycle, sort_order, is_active) values
  ('cp',   '{"fr":"CP","en":"Year 2"}',         'primaire', 1,  true),
  ('ce1',  '{"fr":"CE1","en":"Year 3"}',        'primaire', 2,  true),
  ('ce2',  '{"fr":"CE2","en":"Year 4"}',        'primaire', 3,  true),
  ('cm1',  '{"fr":"CM1","en":"Year 5"}',        'primaire', 4,  true),
  ('cm2',  '{"fr":"CM2","en":"Year 6"}',        'primaire', 5,  true),
  ('6e',   '{"fr":"Sixième","en":"Year 7"}',    'college',  6,  true),
  ('5e',   '{"fr":"Cinquième","en":"Year 8"}',  'college',  7,  true),
  ('4e',   '{"fr":"Quatrième","en":"Year 9"}',  'college',  8,  true),
  ('3e',   '{"fr":"Troisième","en":"Year 10"}', 'college',  9,  true),
  ('2nde', '{"fr":"Seconde","en":"Year 11"}',   'lycee',    10, true),
  ('1ere', '{"fr":"Première","en":"Year 12"}',  'lycee',    11, true),
  ('tle',  '{"fr":"Terminale","en":"Year 13"}', 'lycee',    12, true)
on conflict (code) do nothing;
