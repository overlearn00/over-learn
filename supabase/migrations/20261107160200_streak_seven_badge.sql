-- UNE SÉRIE DE SEPT JOURS, ET LA PIÈCE QU'ELLE OUVRE.
--
-- POURQUOI MAINTENANT. Le scénario que les testeurs doivent jouer est « sept
-- jours d'affilée », et jusqu'ici le plus long badge de série en demandait
-- trois. Un scénario qui ne correspond à aucun badge ne vérifie rien : le test
-- passerait sans qu'aucune règle de série longue n'ait jamais tourné.
--
-- Pourquoi sept et pas cinq : une semaine entière est le premier palier qui
-- traverse un week-end. C'est là que la régularité d'un enfant se joue
-- réellement, et c'est aussi le seuil que le calcul de série ne peut pas
-- atteindre par hasard.
--
-- Comme les autres, ces deux lignes sont du CONTENU : elles s'éditent depuis
-- l'administration (libellé, description, seuil) sans migration.

insert into public.badges (code, label, description, icon_name, status, sort_order, rule) values
  ('sept-jours',
   '{"fr":"Une semaine entière","en":"A whole week"}',
   '{"fr":"Sept jours d''affilée avec au moins une réponse.","en":"Seven days in a row with at least one answer."}',
   'medal', 'published', 45,
   '{"type":"streak_days","count":7}')
on conflict (code) do nothing;

-- La pièce d'avatar que ce badge ouvre. `shape_key` doit être une forme que le
-- composant sait dessiner : `acc-4` est ajoutée au même commit. Une pièce dont
-- la forme n'existe pas s'afficherait comme une absence, et l'enfant croirait
-- avoir gagné le vide.
insert into public.avatar_items (key, category, label, shape_key, unlock_badge_code, sort_order, status) values
  ('medaille', 'accessory', '{"fr":"Médaille","en":"Medal"}', 'acc-4', 'sept-jours', 40, 'published')
on conflict (key) do nothing;
