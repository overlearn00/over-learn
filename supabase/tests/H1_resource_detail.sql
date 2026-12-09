-- L'ILLUSTRATION D'UNE RESSOURCE EST DÉCIDÉE PAR LA BASE, PAS PAR UN CLIENT.
--
-- Lot H. La jointure `media` vivait en TypeScript dans `apps/web/lib/
-- resources.ts` ; l'onglet « Cours » d'Android a donc été livré sans
-- illustration plutôt que d'en écrire une troisième copie.
--
-- Ce que ces épreuves cherchent à casser :
--   * rendre l'image d'une ressource dont la FICHE D'IMAGE est en brouillon —
--     un enfant verrait une image qu'Aïda n'a pas validée ;
--   * faire disparaître la RESSOURCE ENTIÈRE quand son image est en brouillon,
--     ce qui arrive dès qu'on écrit `m.status = 'published'` dans le `where`
--     au lieu de la condition de jointure. C'est la faute classique, et elle
--     prive l'enfant du texte en croyant le protéger ;
--   * rendre une ressource en BROUILLON, ou dont la date de publication est à
--     venir, à qui connaît son adresse ;
--   * traiter l'absence d'illustration comme une erreur : un `null` est normal
--     et doit rendre la fiche quand même, avec ses pages ;
--   * laisser un visiteur non connecté appeler la fonction.
begin;
create extension if not exists pgtap with schema extensions;

select plan(13);

-- ------------------------------------------------------------- fixtures
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000d1a01'::uuid,
   'authenticated', 'authenticated', 'illustration.parent@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

-- Le thème est OBLIGATOIRE sur un texte (`theme_slug` not null depuis la
-- migration des thèmes) : il est posé ici pour que les textes existent, il ne
-- joue aucun rôle dans ce que ces épreuves vérifient.
insert into public.themes (slug, label, sort_order, status)
values ('h1-theme', '{"fr":"Thème du lot H"}', 960, 'published');

-- DEUX FICHES D'IMAGE, TOUTES DEUX PUBLIÉES POUR COMMENCER, et c'est la
-- première leçon de ce fichier.
--
-- La base REFUSE de publier un texte dont l'illustration n'est pas publiée
-- (`content_publish_blocker`, « l'image d'illustration n'est pas publiée »,
-- OL031). L'état dangereux ne peut donc pas être SEMÉ directement — la première
-- version de ce test a été rejetée par ce garde-fou, et c'était lui qui avait
-- raison.
--
-- Mais cet état est bel et bien ATTEIGNABLE, par le chemin que prend la vraie
-- vie : Aïda publie un texte avec son image, puis DÉPUBLIE l'image. Le garde-fou
-- ne contrôle qu'au moment de publier (`if new.status = 'published'`), et rien
-- ne protège un texte publié dont l'image recule en brouillon. C'est pour cet
-- état-là que la jointure filtre sur `m.status`, et c'est ce chemin que la
-- fixture reproduit, plus bas.
insert into public.media (id, path, mime_type, byte_size, alt, status) values
  ('00000000-0000-4000-8000-0000000d1b01'::uuid, 'h1/image-publiee.jpg', 'image/jpeg', 2048,
   '{"fr":"Lina au marché, devant l''étal des fruits"}', 'published'),
  ('00000000-0000-4000-8000-0000000d1b02'::uuid, 'h1/image-depubliee.jpg', 'image/jpeg', 1024,
   '{"fr":"Une image qu''Aida a retiree apres coup"}', 'published');

insert into public.texts
  (id, slug, subject_code, level_code, theme_slug, title, body, status, media_id)
values
  -- 1. publié, image publiée : le cas nominal.
  ('00000000-0000-4000-8000-0000000d1e01'::uuid, 'h1-texte-avec-image', 'francais', 'cm1',
   'h1-theme', '{"fr":"Avec illustration"}', '{"fr":"Un corps de texte."}', 'published',
   '00000000-0000-4000-8000-0000000d1b01'::uuid),
  -- 2. publié avec son image ; l'image passera en brouillon juste après.
  ('00000000-0000-4000-8000-0000000d1e02'::uuid, 'h1-texte-image-brouillon', 'francais', 'cm1',
   'h1-theme', '{"fr":"Image retiree apres coup"}', '{"fr":"Un autre corps."}', 'published',
   '00000000-0000-4000-8000-0000000d1b02'::uuid),
  -- 3. publié, SANS image : le repli, et ce n'est pas une erreur.
  ('00000000-0000-4000-8000-0000000d1e03'::uuid, 'h1-texte-sans-image', 'francais', 'cm1',
   'h1-theme', '{"fr":"Sans illustration"}', '{"fr":"Un troisieme corps."}', 'published', null),
  -- 4. BROUILLON : invisible même à qui connaît l'adresse.
  ('00000000-0000-4000-8000-0000000d1e04'::uuid, 'h1-texte-brouillon', 'francais', 'cm1',
   'h1-theme', '{"fr":"Brouillon"}', '{"fr":"Un corps cache."}', 'draft', null);

-- 5. publié, mais PAS ENCORE : la date de publication est à venir.
insert into public.texts
  (id, slug, subject_code, level_code, theme_slug, title, body, status, publish_at, media_id)
values
  ('00000000-0000-4000-8000-0000000d1e05'::uuid, 'h1-texte-plus-tard', 'francais', 'cm1',
   'h1-theme', '{"fr":"Plus tard"}', '{"fr":"Pas encore lisible."}', 'published',
   now() + interval '1 day', '00000000-0000-4000-8000-0000000d1b01'::uuid);

-- AÏDA RETIRE L'IMAGE D'UN TEXTE DÉJÀ PUBLIÉ.
--
-- Rien ne l'en empêche, et ce n'est pas un trou : une image peut être retirée
-- parce qu'elle est fausse, mal créditée ou inadaptée, et il serait pire
-- d'obliger à dépublier le texte avec elle. C'est précisément pourquoi la
-- lecture doit filtrer : le texte reste lisible, l'image disparaît.
update public.media
   set status = 'draft'
 where id = '00000000-0000-4000-8000-0000000d1b02'::uuid;

-- LE SEMIS EST VÉRIFIÉ AVANT DE S'APPUYER DESSUS. Si une migration future
-- interdisait de dépublier une image en service, ce test cesserait de prouver
-- quoi que ce soit — et il vaut mieux l'apprendre par cette ligne que par un
-- vert trompeur.
select ok(
  exists (
    select 1
      from public.texts as t
      join public.media as m on m.id = t.media_id
     where t.slug = 'h1-texte-image-brouillon'
       and t.status = 'published'
       and m.status = 'draft'
  ),
  'L''état dangereux est ATTEIGNABLE : un texte publié dont l''image a été retirée'
);

-- ====================================================== un parent connecté
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-0000000d1a01',
    'role', 'authenticated'
  )::text,
  true
);

-- 1 — le cas nominal : le chemin et le texte de remplacement arrivent.
select is(
  public.resource_detail('text', 'h1-texte-avec-image') ->> 'media_path',
  'h1/image-publiee.jpg',
  'Une image PUBLIÉE sort avec son chemin'
);

select is(
  public.resource_detail('text', 'h1-texte-avec-image') #>> '{media_alt,fr}',
  'Lina au marché, devant l''étal des fruits',
  'Le texte de remplacement voyage avec le chemin — sans lui, un enfant au lecteur d''écran n''a rien'
);

-- 2 — L'IMAGE EN BROUILLON NE SORT PAS, ET LE TEXTE RESTE LISIBLE.
-- Un `is(..., null)` dépend de la résolution d'un type polymorphe ; `is null`
-- ne dépend de rien, et c'est une nullité qu'on vérifie, pas une égalité.
select ok(
  public.resource_detail('text', 'h1-texte-image-brouillon') ->> 'media_path' is null,
  'Une image EN BROUILLON ne sort pas : un enfant ne voit pas ce qu''Aïda n''a pas validé'
);

select is(
  public.resource_detail('text', 'h1-texte-image-brouillon') ->> 'slug',
  'h1-texte-image-brouillon',
  'Et la RESSOURCE reste rendue : le filtre est dans la jointure, pas dans le where'
);

select ok(
  jsonb_array_length(public.resource_detail('text', 'h1-texte-image-brouillon') -> 'pages') > 0,
  'Le texte dont l''image est en brouillon garde ses pages : il se lit, sans illustration'
);

-- 3 — LE REPLI : pas d'image du tout, et ce n'est pas une erreur.
select ok(
  public.resource_detail('text', 'h1-texte-sans-image') ->> 'media_path' is null,
  'Une ressource SANS illustration rend un null, pas une erreur'
);

select ok(
  public.resource_detail('text', 'h1-texte-sans-image') ->> 'media_alt' is null,
  'Pas d''image, pas de texte de remplacement'
);

select ok(
  jsonb_array_length(public.resource_detail('text', 'h1-texte-sans-image') -> 'pages') > 0,
  'Et elle se lit normalement : le repli ne coûte rien au contenu'
);

-- 4 — LES ACCÈS INTERDITS, TENTÉS.
select ok(
  public.resource_detail('text', 'h1-texte-brouillon') is null,
  'Un BROUILLON reste introuvable, même à qui connaît son adresse'
);

select ok(
  public.resource_detail('text', 'h1-texte-plus-tard') is null,
  'Une publication DATÉE DEMAIN n''est pas lisible aujourd''hui'
);

select ok(
  public.resource_detail('text', 'h1-adresse-inventee') is null,
  'Une adresse inventée rend null — introuvable, et non échec'
);

-- 5 — UN VISITEUR NON CONNECTÉ N'ENTRE PAS.
set local role anon;
select throws_ok(
  $$select public.resource_detail('text', 'h1-texte-avec-image')$$,
  '42501',
  null,
  'Un visiteur NON CONNECTÉ ne peut pas appeler la fonction'
);

select * from finish();
rollback;
