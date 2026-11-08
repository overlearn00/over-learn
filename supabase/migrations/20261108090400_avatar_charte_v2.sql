-- L'AVATAR SELON LA CHARTE v2 (design v1).
--
-- Avant : trois teints nommés « clair », « moyen », « foncé », trois tenues,
-- trois accessoires. La charte demande autre chose, et la différence n'est pas
-- cosmétique :
--
--   * HUIT teints, NUMÉROTÉS de 1 à 8, « nommé par numéro et non par référence
--     ethnique ». Trois teints nommés par leur clarté, c'est une échelle de
--     comparaison ; huit teints numérotés, c'est un choix.
--   * des axes INDÉPENDANTS (teint, cheveux ou couvre-chef, tenue, accessoires)
--     « plutôt que par packs figés ». Rien n'associe une coiffure à un teint.
--   * cinq PALETTES VESTIMENTAIRES nommées (Streetwear, Gothique, Classique,
--     Bohème, Sportif), avec « une même construction visuelle : formes rondes,
--     contours doux ».
--
-- Les anciennes clés de teint sont REMPLACÉES, et les avatars déjà enregistrés
-- sont repris : un enfant qui avait choisi « teint moyen » ne doit pas perdre
-- son avatar. La correspondance est volontairement au milieu de la plage
-- d'origine (clair -> 2, moyen -> 4, foncé -> 7), et elle est écrite ici une
-- fois pour toutes.
--
-- Les clés des autres catégories NE CHANGENT PAS : seules leurs formes sont
-- renommées. C'est ce qui évite de toucher `children.avatar` pour elles.

-- =============================================== 1. les huit teints
insert into public.avatar_items (key, category, label, shape_key, unlock_badge_code, sort_order, status) values
  ('teint-1', 'skin', '{"fr":"Teint 1","en":"Skin 1"}', 'skin-1', null, 11, 'published'),
  ('teint-2', 'skin', '{"fr":"Teint 2","en":"Skin 2"}', 'skin-2', null, 12, 'published'),
  ('teint-3', 'skin', '{"fr":"Teint 3","en":"Skin 3"}', 'skin-3', null, 13, 'published'),
  ('teint-4', 'skin', '{"fr":"Teint 4","en":"Skin 4"}', 'skin-4', null, 14, 'published'),
  ('teint-5', 'skin', '{"fr":"Teint 5","en":"Skin 5"}', 'skin-5', null, 15, 'published'),
  ('teint-6', 'skin', '{"fr":"Teint 6","en":"Skin 6"}', 'skin-6', null, 16, 'published'),
  ('teint-7', 'skin', '{"fr":"Teint 7","en":"Skin 7"}', 'skin-7', null, 17, 'published'),
  ('teint-8', 'skin', '{"fr":"Teint 8","en":"Skin 8"}', 'skin-8', null, 18, 'published')
on conflict (key) do update
  set category = excluded.category,
      label = excluded.label,
      shape_key = excluded.shape_key,
      sort_order = excluded.sort_order,
      status = excluded.status;

-- Reprise des avatars existants. `jsonb_set` et non une réécriture complète :
-- on ne touche qu'à la clé `skin`, le reste de l'avatar est conservé.
update public.children as c
   set avatar = jsonb_set(
         c.avatar,
         array['skin'],
         to_jsonb(
           case c.avatar ->> 'skin'
             when 'teint-clair' then 'teint-2'
             when 'teint-moyen' then 'teint-4'
             when 'teint-fonce' then 'teint-7'
             else c.avatar ->> 'skin'
           end
         )
       )
 where c.avatar ? 'skin'
   and c.avatar ->> 'skin' in ('teint-clair', 'teint-moyen', 'teint-fonce');

delete from public.avatar_items
 where key in ('teint-clair', 'teint-moyen', 'teint-fonce');

-- =============================================== 2. cheveux et couvre-chef
-- Les quatre clés existantes gardent leur identité et changent de forme. La
-- nuance de cheveux est portée par un suffixe `-t<1..4>` : la forme et la
-- couleur restent deux axes, comme le demande la charte.
update public.avatar_items set shape_key = 'hair-court'   where key = 'cheveux-courts';
update public.avatar_items set shape_key = 'hair-long'    where key = 'cheveux-longs';
update public.avatar_items set shape_key = 'hair-boucle'  where key = 'cheveux-boucles';
update public.avatar_items set shape_key = 'hair-tresses' where key = 'cheveux-tresses';

insert into public.avatar_items (key, category, label, shape_key, unlock_badge_code, sort_order, status) values
  ('cheveux-courts-brun',   'hair', '{"fr":"Cheveux courts, bruns","en":"Short hair, brown"}',   'hair-court-t2',   null, 11, 'published'),
  ('cheveux-courts-chatain','hair', '{"fr":"Cheveux courts, châtains","en":"Short hair, light brown"}', 'hair-court-t3', null, 12, 'published'),
  ('cheveux-courts-blond',  'hair', '{"fr":"Cheveux courts, blonds","en":"Short hair, blond"}',  'hair-court-t4',   null, 13, 'published'),
  ('cheveux-longs-brun',    'hair', '{"fr":"Cheveux longs, bruns","en":"Long hair, brown"}',     'hair-long-t2',    null, 21, 'published'),
  ('cheveux-longs-blond',   'hair', '{"fr":"Cheveux longs, blonds","en":"Long hair, blond"}',    'hair-long-t4',    null, 22, 'published'),
  ('cheveux-boucles-brun',  'hair', '{"fr":"Cheveux bouclés, bruns","en":"Curly hair, brown"}',  'hair-boucle-t2',  null, 31, 'published'),
  ('cheveux-boucles-chatain','hair','{"fr":"Cheveux bouclés, châtains","en":"Curly hair, light brown"}','hair-boucle-t3', null, 32, 'published'),
  ('foulard',               'hair', '{"fr":"Foulard","en":"Headscarf"}',                         'hair-foulard',    null, 41, 'published'),
  ('foulard-clair',         'hair', '{"fr":"Foulard clair","en":"Light headscarf"}',             'hair-foulard-t4', null, 42, 'published')
on conflict (key) do nothing;

-- =============================================== 3. les cinq palettes de tenue
update public.avatar_items set shape_key = 'outfit-classique' where key = 'tenue-simple';
update public.avatar_items set shape_key = 'outfit-streetwear' where key = 'tenue-rayee';
update public.avatar_items set shape_key = 'outfit-boheme'     where key = 'tenue-cape';

update public.avatar_items
   set label = '{"fr":"Tenue classique","en":"Classic outfit"}'
 where key = 'tenue-simple';
update public.avatar_items
   set label = '{"fr":"Tenue streetwear","en":"Streetwear outfit"}'
 where key = 'tenue-rayee';
update public.avatar_items
   set label = '{"fr":"Tenue bohème","en":"Boho outfit"}'
 where key = 'tenue-cape';

insert into public.avatar_items (key, category, label, shape_key, unlock_badge_code, sort_order, status) values
  ('tenue-gothique', 'outfit', '{"fr":"Tenue gothique","en":"Gothic outfit"}', 'outfit-gothique', null, 40, 'published'),
  ('tenue-sportif',  'outfit', '{"fr":"Tenue de sport","en":"Sports outfit"}', 'outfit-sportif',  null, 50, 'published')
on conflict (key) do nothing;

-- =============================================== 4. accessoires et fonds
update public.avatar_items set shape_key = 'acc-lunettes'   where key = 'lunettes';
update public.avatar_items set shape_key = 'acc-casquette'  where key = 'casquette';
update public.avatar_items set shape_key = 'acc-etoile'     where key = 'etoile';
update public.avatar_items set shape_key = 'bg-uni'         where key = 'fond-uni';
update public.avatar_items set shape_key = 'bg-cercles'     where key = 'fond-cercles';

-- La médaille de la série de sept jours existe déjà ; sa forme était numérotée
-- (`acc-4`) et n'est plus dessinée sous ce nom.
insert into public.avatar_items (key, category, label, shape_key, unlock_badge_code, sort_order, status) values
  ('medaille', 'accessory', '{"fr":"Médaille","en":"Medal"}', 'acc-medaille', 'sept-jours', 40, 'published')
on conflict (key) do update
  set shape_key = excluded.shape_key,
      status = excluded.status;

-- Si le badge de sept jours n'existe pas sous ce code, la pièce reste libre
-- plutôt que de pointer vers un badge absent — mieux vaut une pièce gagnable
-- qu'une pièce morte.
update public.avatar_items as ai
   set unlock_badge_code = null
 where ai.key = 'medaille'
   and not exists (select 1 from public.badges as b where b.code = ai.unlock_badge_code);

-- =============================================== 5. filet de sécurité
-- Une pièce dont la forme n'existe plus dans le composant ne dessinerait rien :
-- l'enfant la choisirait et ne verrait aucun changement. Après les
-- renommages ci-dessus il ne doit plus en rester aucune ; si une arrive par
-- ailleurs (un jeu de démonstration, un import), on la refuse ici plutôt que de
-- la laisser proposer un avatar invisible.
--
-- `set_child_avatar` n'accepte que les pièces publiées : passer celles-ci en
-- brouillon les retire des choix. Les avatars déjà enregistrés ne sont PAS
-- vidés — la valeur reste dans `children.avatar`, et l'écran de l'avatar
-- redemandera un choix à la prochaine modification.
update public.avatar_items
   set status = 'draft'
 where status = 'published'
   -- Les TEINTS restent numérotés : c'est la charte qui le demande, et
   -- `skin-4` est une forme parfaitement valide. Le filet ne vise que les
   -- formes numérotées des AUTRES catégories, qui sont celles de la design v0.
   and shape_key ~ '^(hair|outfit|acc|bg)-[0-9]+$';
