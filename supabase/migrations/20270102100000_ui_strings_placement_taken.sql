-- Un test de positionnement terminé, sans niveau suggéré : le parent lisait « Aucun test ».
insert into public.ui_strings (key, lang, value, context) values
  ('placement.taken', 'fr', 'Test passé le {date}', 'Espace parent, progression : test terminé, aucun niveau suggéré'),
  ('placement.taken', 'en', 'Test taken on {date}', 'Parent area, progress: test finished, no suggested level')
on conflict (key, lang) do nothing;
