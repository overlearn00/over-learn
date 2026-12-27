-- DEUX RÈGLES DESCENDUES DES ÉCRANS DANS LA BASE (lot W2).
--
--   * supprimer une image, fiche ou fichier, est réservé à l'administration ;
--   * l'adresse d'un texte ne change plus hors du brouillon.
--
-- On tente l'accès interdit, puis chaque chemin légitime qui touche aux mêmes lignes :
-- dépôt d'image raté, import « mettre à jour », restauration d'une révision.
begin;
create extension if not exists pgtap with schema extensions;

select plan(24);

insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000f2a01',
   'authenticated', 'authenticated', 'w2.editeur@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000f2a02',
   'authenticated', 'authenticated', 'w2.admin@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

insert into public.staff_members (user_id, role) values
  ('00000000-0000-4000-8000-0000000f2a01', 'editor'),
  ('00000000-0000-4000-8000-0000000f2a02', 'admin');

insert into public.themes (slug, label, sort_order, status) values
  ('w2-theme', '{"fr":"Thème du lot W2"}', 960, 'published');

insert into public.media (id, path, mime_type, byte_size, alt, status) values
  ('00000000-0000-4000-8000-0000000f2f01', 'w2-brouillon.jpg', 'image/jpeg', 1024,
   '{"fr":"Une image en brouillon"}', 'draft'),
  ('00000000-0000-4000-8000-0000000f2f02', 'w2-publiee.jpg', 'image/jpeg', 1024,
   '{"fr":"Une image publiée"}', 'published');

insert into storage.objects (bucket_id, name) values
  ('media', 'w2-brouillon.jpg'),
  ('media', 'w2-orphelin.jpg');

insert into public.texts (id, slug, subject_code, level_code, theme_slug, title, body, status) values
  ('00000000-0000-4000-8000-0000000f2d01', 'w2-brouillon', 'francais', 'ce2', 'w2-theme',
   '{"fr":"Brouillon"}', '{"fr":"Un corps."}', 'draft'),
  ('00000000-0000-4000-8000-0000000f2d02', 'w2-publie', 'francais', 'ce2', 'w2-theme',
   '{"fr":"Publié"}', '{"fr":"Un corps."}', 'published'),
  ('00000000-0000-4000-8000-0000000f2d03', 'w2-relecture', 'francais', 'ce2', 'w2-theme',
   '{"fr":"En relecture"}', '{"fr":"Un corps."}', 'review'),
  ('00000000-0000-4000-8000-0000000f2d04', 'w2-archive', 'francais', 'ce2', 'w2-theme',
   '{"fr":"Archivé"}', '{"fr":"Un corps."}', 'archived');

-- Des photos prises quand ces textes portaient une autre adresse.
insert into public.content_revisions (entity_type, entity_id, revision, snapshot)
select 'text', t.id, 900,
       to_jsonb(t) || '{"slug":"w2-ancienne-adresse","body":{"fr":"Le corps d''avant."}}'::jsonb
  from public.texts as t
 where t.id = '00000000-0000-4000-8000-0000000f2d02';

insert into public.content_revisions (entity_type, entity_id, revision, snapshot)
select 'text', t.id, 900, to_jsonb(t) || '{"slug":"w2-brouillon-avant"}'::jsonb
  from public.texts as t
 where t.id = '00000000-0000-4000-8000-0000000f2d01';

-- Le stockage refuse un `delete` en SQL, toutes politiques confondues : son API lève
-- ce verrou avant d'agir. On fait de même, pour éprouver les POLITIQUES.
select set_config('storage.allow_delete_query', 'true', true);

-- ==================================================== un éditeur, second facteur
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000f2a01',
                    'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

-- ------------------------------------------------------------------- les images
select is_empty(
  $$delete from public.media
     where path in ('w2-brouillon.jpg', 'w2-publiee.jpg') returning id$$,
  'Un éditeur ne supprime aucune fiche d''image, brouillon ou publiée'
);

select is(
  (select count(*)::int from public.media where path in ('w2-brouillon.jpg', 'w2-publiee.jpg')),
  2,
  'Les deux fiches sont là, et il lit toujours le brouillon'
);

select isnt_empty(
  $$update public.media set alt = '{"fr":"Une meilleure description"}'
     where path = 'w2-brouillon.jpg' returning id$$,
  'Il corrige toujours une description'
);

select lives_ok(
  $$insert into public.media (path, mime_type, byte_size, alt)
    values ('w2-deposee.jpg', 'image/jpeg', 10, '{"fr":"Déposée par un éditeur"}')$$,
  'Il écrit toujours la fiche d''une image déposée'
);

select lives_ok(
  $$insert into storage.objects (bucket_id, name) values ('media', 'w2-deposee.jpg')$$,
  'Et il dépose toujours un fichier'
);

select is_empty(
  $$delete from storage.objects
     where bucket_id = 'media' and name = 'w2-brouillon.jpg' returning id$$,
  'Il n''efface pas le fichier d''une image qui a sa fiche'
);

select is_empty(
  $$update storage.objects set name = 'w2-ailleurs.jpg'
     where bucket_id = 'media' and name = 'w2-brouillon.jpg' returning id$$,
  'Il ne le déplace pas non plus'
);

select isnt_empty(
  $$delete from storage.objects
     where bucket_id = 'media' and name = 'w2-orphelin.jpg' returning id$$,
  'Il retire un fichier sans fiche : c''est la suite d''un dépôt raté'
);

-- ------------------------------------------------------------ l'adresse d'un texte
select throws_ok(
  $$update public.texts set slug = 'w2-autre' where slug = 'w2-publie'$$,
  'OL072', null,
  'L''adresse d''un texte publié ne change plus'
);

select throws_ok(
  $$update public.texts set slug = 'w2-autre' where slug = 'w2-relecture'$$,
  'OL072', null,
  'Ni celle d''un texte en relecture'
);

select throws_ok(
  $$update public.texts set slug = 'w2-autre' where slug = 'w2-archive'$$,
  'OL072', null,
  'Ni celle d''un texte archivé'
);

select throws_ok(
  $$update public.texts set slug = 'w2-autre', status = 'draft' where slug = 'w2-publie'$$,
  'OL072', null,
  'Ni en le dépubliant dans la même écriture'
);

select lives_ok(
  $$update public.texts set slug = 'w2-brouillon-corrige' where slug = 'w2-brouillon'$$,
  'Celle d''un brouillon se corrige'
);

select lives_ok(
  $$update public.texts set slug = 'w2-publie', title = '{"fr":"Publié, corrigé"}'
     where slug = 'w2-publie'$$,
  'Réécrire la même adresse n''est pas la changer'
);

-- --------------------------------------------------- l'import « mettre à jour »
select is(
  (public.import_content('text', $json$[
     {"slug":"w2-publie","subject_code":"francais","level_code":"ce2","theme_slug":"w2-theme",
      "title_fr":"Titre importé","body_fr":"Un corps importé."}
   ]$json$::jsonb, true) ->> 'updated')::int,
  1,
  'L''import met toujours à jour un texte publié'
);

select is(
  (select title ->> 'fr' from public.texts where slug = 'w2-publie'),
  'Titre importé',
  'Son titre a changé, pas son adresse'
);

-- ------------------------------------------------------ restaurer une révision
select lives_ok(
  $$select public.restore_content_revision(
      'text', '00000000-0000-4000-8000-0000000f2d02', 900)$$,
  'Restaurer un texte publié marche, même si la photo porte une autre adresse'
);

select results_eq(
  $$select slug, body ->> 'fr', status::text from public.texts
     where id = '00000000-0000-4000-8000-0000000f2d02'$$,
  $$values ('w2-publie', 'Le corps d''avant.', 'published')$$,
  'Le corps est revenu ; l''adresse et le statut n''ont pas bougé'
);

select lives_ok(
  $$select public.restore_content_revision(
      'text', '00000000-0000-4000-8000-0000000f2d01', 900)$$,
  'Restaurer un brouillon marche'
);

select is(
  (select slug from public.texts where id = '00000000-0000-4000-8000-0000000f2d01'),
  'w2-brouillon-avant',
  'Et un brouillon retrouve l''adresse de la photo'
);

-- ===================================================== un administrateur
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000f2a02',
                    'role', 'authenticated', 'aal', 'aal1')::text,
  true
);

select is_empty(
  $$delete from public.media where path = 'w2-publiee.jpg' returning id$$,
  'Sans second facteur, un administrateur ne supprime rien'
);

select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000f2a02',
                    'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select throws_ok(
  $$update public.texts set slug = 'w2-autre' where slug = 'w2-publie'$$,
  'OL072', null,
  'L''adresse est figée pour l''administration aussi'
);

select isnt_empty(
  $$delete from storage.objects
     where bucket_id = 'media' and name = 'w2-brouillon.jpg' returning id$$,
  'Un administrateur efface le fichier d''une image'
);

select isnt_empty(
  $$delete from public.media where path = 'w2-brouillon.jpg' returning id$$,
  'Et sa fiche'
);

select * from finish();
rollback;
