-- LE CONFORT DE LECTURE S'ÉCRIT PAR LA BASE, ET ELLE TIENT LES BORNES.
--
-- Déplacement S1 de `docs/ios/logique-a-deplacer.md`. Les bornes et la liste
-- des polices vivaient dans `apps/web` : donc dans un client sur trois. Une
-- version iOS qui enverrait une taille de `2.0` l'écrivait telle quelle, et
-- l'écran de lecture devenait inutilisable.
--
-- Ce que ces tests cherchent à casser :
--
--   * écrire un nombre hors bornes — il doit être RAMENÉ, pas refusé : un
--     curseur qui glisse trop loin reste un geste maladroit ;
--   * écrire une police ou un thème hors liste — refusé, parce qu'aucun geste
--     de l'interface ne peut le produire ;
--   * perdre une clé qu'on n'a pas demandé de changer. C'est le vrai défaut
--     corrigé ici : la fusion était faite côté client, « lire, modifier,
--     réécrire », donc un enfant qui réglait son interligne sur la tablette
--     effaçait le thème que son frère venait de choisir sur le téléphone ;
--   * écrire sur l'enfant d'un autre compte — aucun effet, et aucune
--     indication que la ligne existe ;
--   * casser la lecture d'une ligne vide ou d'un ancien format, au lieu de
--     retomber sur les défauts ;
--   * laisser un visiteur anonyme appeler la fonction.
begin;
create extension if not exists pgtap with schema extensions;

select plan(20);

-- ------------------------------------------------------------- fixtures
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000c2a01',
   'authenticated', 'authenticated', 'lecture.parent@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000c2a02',
   'authenticated', 'authenticated', 'lecture.voisin@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  -- TROIS COMPTES, ET NON DEUX, PARCE QUE LA LIMITE EST UNE RÈGLE DU PRODUIT.
  -- `max_children_per_account` vaut 2 (migration `20261111140300`), et le
  -- trigger `children_limit_guard` refuse le troisième profil avec OL002. Ce
  -- fichier a besoin de trois profils réglés différemment du côté appelant :
  -- Lina et Elio remplissent le premier compte, Nour prend celui-ci, et Sacha
  -- reste chez le voisin. Desserrer la limite dans la fixture aurait été plus
  -- court, et aurait caché le jour où elle rebouge.
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000c2a03',
   'authenticated', 'authenticated', 'lecture.ancien-format@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

insert into public.children (id, parent_id, first_name, level_code, reading_preferences) values
  -- L'enfant du compte qui appelle, avec un confort déjà réglé : c'est lui qui
  -- prouve qu'une clé non transmise ne bouge pas.
  ('00000000-0000-4000-8000-0000000c2c01', '00000000-0000-4000-8000-0000000c2a01',
   'Lina', 'ce2',
   '{"size": 1.15, "line": 2.0, "letter": 0.06, "rate": 0.8, "font": "atkinson", "theme": "dark"}'),

  -- Une ligne jamais réglée : c'est l'état par défaut de la colonne.
  ('00000000-0000-4000-8000-0000000c2c02', '00000000-0000-4000-8000-0000000c2a01',
   'Elio', 'cm1', '{}'),

  -- Un ancien format, ou un client qui a écrit n'importe quoi : des chaînes là
  -- où on attend des nombres, une police et un thème hors liste.
  -- Nour est rangée sous son propre compte : Lina et Elio remplissent déjà la
  -- limite de deux profils, et c'est la limite qui a raison.
  ('00000000-0000-4000-8000-0000000c2c03', '00000000-0000-4000-8000-0000000c2a03',
   'Nour', 'cm2',
   '{"size": "grand", "line": null, "letter": "serre", "rate": 42, "font": "comic", "theme": 7, "zoom": 3}'),

  -- L'enfant du voisin. Son confort est reconnaissable : s'il bouge d'un
  -- millimètre, le cloisonnement a sauté.
  ('00000000-0000-4000-8000-0000000c2c04', '00000000-0000-4000-8000-0000000c2a02',
   'Sacha', '6e',
   '{"size": 1.35, "line": 1.6, "letter": 0.02, "rate": 1.2, "font": "opendyslexic", "theme": "light"}');

-- ------------------------------------------------- le parent, devant l'écran
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-0000000c2a01',
    'role', 'authenticated',
    'aal', 'aal1'
  )::text,
  true
);

-- --- A. Un nombre hors bornes est RAMENÉ ----------------------------------
-- Le cas qui a motivé le déplacement : une taille de 9 est écrite à 1,6, et
-- l'écran reste lisible.
select is(
  (public.set_reading_preferences(
     '00000000-0000-4000-8000-0000000c2c01', p_size => 9
   ) ->> 'size')::numeric,
  1.6::numeric,
  'Une taille de 9 est ramenée au maximum (1,6)'
);

select is(
  (public.set_reading_preferences(
     '00000000-0000-4000-8000-0000000c2c01', p_size => -3
   ) ->> 'size')::numeric,
  1::numeric,
  'Une taille négative est ramenée au minimum (1)'
);

select is(
  (public.set_reading_preferences(
     '00000000-0000-4000-8000-0000000c2c01', p_line => 0.2
   ) ->> 'line')::numeric,
  1.4::numeric,
  'Un interligne de 0,2 est ramené au minimum (1,4)'
);

select is(
  (public.set_reading_preferences(
     '00000000-0000-4000-8000-0000000c2c01', p_letter => 5
   ) ->> 'letter')::numeric,
  0.12::numeric,
  'Un espacement de 5 est ramené au maximum (0,12)'
);

select is(
  (public.set_reading_preferences(
     '00000000-0000-4000-8000-0000000c2c01', p_rate => 9
   ) ->> 'rate')::numeric,
  1.4::numeric,
  'Une vitesse de 9 est ramenée au maximum (1,4)'
);

-- --- B. Une police ou un thème hors liste est REFUSÉ -----------------------
-- Pas ramené : les deux listes sont fermées et l'interface n'offre que leurs
-- valeurs. Une autre valeur ne vient d'aucun geste, donc d'un client modifié,
-- et un repli silencieux sur le défaut laisserait l'enfant sans explication.
select throws_ok(
  $$select public.set_reading_preferences(
      '00000000-0000-4000-8000-0000000c2c01', p_font => 'comic-sans'
    )$$,
  'OL070',
  null,
  'Une police inconnue est refusée par la base (OL070)'
);

select throws_ok(
  $$select public.set_reading_preferences(
      '00000000-0000-4000-8000-0000000c2c01', p_theme => 'sepia'
    )$$,
  'OL071',
  null,
  'Un thème inconnu est refusé par la base (OL071)'
);

-- Les trois polices de la charte passent, elles : on refuse une liste fermée,
-- on ne refuse pas le réglage.
select is(
  public.set_reading_preferences(
    '00000000-0000-4000-8000-0000000c2c01', p_font => 'opendyslexic'
  ) ->> 'font',
  'opendyslexic',
  'Une police de la liste est acceptée et rendue telle quelle'
);

-- --- C. Une clé non fournie reste INCHANGÉE -------------------------------
-- Le coeur du lot. On repose un état connu, puis on n'envoie QUE la taille.
select lives_ok(
  $$select public.set_reading_preferences(
      '00000000-0000-4000-8000-0000000c2c01',
      p_size => 1.15, p_line => 2.0, p_letter => 0.06, p_rate => 0.8,
      p_font => 'atkinson', p_theme => 'dark'
    )$$,
  'On repose un confort complet et connu'
);

select ok(
  (select (v ->> 'size')::numeric = 1.35
      and (v ->> 'line')::numeric = 2.0
      and (v ->> 'letter')::numeric = 0.06
      and (v ->> 'rate')::numeric = 0.8
      and v ->> 'font' = 'atkinson'
      and v ->> 'theme' = 'dark'
     from (select public.set_reading_preferences(
             '00000000-0000-4000-8000-0000000c2c01', p_size => 1.35
           ) as v) as called),
  'Envoyer la seule taille ne touche ni l''interligne, ni l''espacement, ni la vitesse, ni la police, ni le thème'
);

-- Et le cas exact de `setThemeAction` : le thème seul, et les cinq autres clés
-- survivent. C'est ce que faisait la lecture-puis-réécriture côté client, en
-- s'exposant à une course entre deux appareils.
select ok(
  (select v ->> 'theme' = 'light'
      and (v ->> 'size')::numeric = 1.35
      and (v ->> 'line')::numeric = 2.0
      and (v ->> 'letter')::numeric = 0.06
      and (v ->> 'rate')::numeric = 0.8
      and v ->> 'font' = 'atkinson'
     from (select public.set_reading_preferences(
             '00000000-0000-4000-8000-0000000c2c01', p_theme => 'light'
           ) as v) as called),
  'Envoyer le seul thème ne touche aucune des cinq autres clés'
);

-- --- D. Ce qui est rendu est ce que la ligne porte ------------------------
-- Pour que le client n'ait pas à relire après écriture. Un écart ici
-- signifierait qu'il affiche autre chose que ce qui est enregistré.
--
-- L'écriture est faite UNE PREMIÈRE FOIS ici : l'appel de l'assertion suivante
-- est alors idempotent, et l'ordre dans lequel Postgres évalue les deux côtés
-- du `is()` ne peut plus fausser la comparaison.
select lives_ok(
  $$select public.set_reading_preferences(
      '00000000-0000-4000-8000-0000000c2c01', p_rate => 1.1
    )$$,
  'La vitesse de lecture s''écrit'
);

select is(
  public.set_reading_preferences(
    '00000000-0000-4000-8000-0000000c2c01', p_rate => 1.1
  ),
  (select reading_preferences from public.children
    where id = '00000000-0000-4000-8000-0000000c2c01'),
  'Le JSONB rendu est exactement celui que la ligne porte après écriture'
);

-- --- E. Une ligne vide ou d'un ancien format retombe sur les défauts ------
select ok(
  (select (v ->> 'size')::numeric = 1
      and (v ->> 'line')::numeric = 1.8
      and (v ->> 'letter')::numeric = 0
      and (v ->> 'rate')::numeric = 1
      and v ->> 'font' = 'lexend'
      and v ->> 'theme' = 'dark'
     from (select public.set_reading_preferences(
             '00000000-0000-4000-8000-0000000c2c02', p_theme => 'dark'
           ) as v) as called),
  'Une ligne à {} ressort complète : les défauts, plus le thème demandé'
);

-- Nour est sous un autre compte, donc on change de parent devant l'écran : la
-- fonction est `SECURITY INVOKER`, c'est la RLS de l'appelant qui décide, et
-- un appel resté sous le premier compte ne toucherait aucune ligne.
reset role;
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-0000000c2a03',
    'role', 'authenticated',
    'aal', 'aal1'
  )::text,
  true
);

select ok(
  (select (v ->> 'size')::numeric = 1
      and (v ->> 'line')::numeric = 1.8
      and (v ->> 'letter')::numeric = 0
      and (v ->> 'rate')::numeric = 42
      and v ->> 'font' = 'lexend'
      and v ->> 'theme' = 'auto'
     from (select public.set_reading_preferences(
             '00000000-0000-4000-8000-0000000c2c03', p_font => 'lexend'
           ) as v) as called),
  'Un ancien format retombe sur les défauts clé par clé, et un nombre déjà stocké n''est pas touché'
);

-- Une clé qu'on ne connaît pas n'est pas détruite au passage : elle pourrait
-- venir d'un client plus récent, et ce n'est pas à cette fonction d'en décider.
select is(
  (select (reading_preferences ->> 'zoom')::numeric from public.children
    where id = '00000000-0000-4000-8000-0000000c2c03'),
  3::numeric,
  'Une clé inconnue de la fonction survit à l''écriture'
);

-- --- F. L'enfant d'un autre compte : aucun effet -------------------------
-- `null`, et non une exception « enfant introuvable » : un refus bavard
-- apprendrait quels identifiants existent.
select is(
  public.set_reading_preferences(
    '00000000-0000-4000-8000-0000000c2c04', p_size => 1.6, p_theme => 'dark'
  ),
  null::jsonb,
  'Écrire sur l''enfant d''un autre compte ne rend rien'
);

-- Un identifiant inventé donne le MÊME résultat : rien ne distingue « pas à
-- toi » de « n'existe pas ».
select is(
  public.set_reading_preferences(
    '00000000-0000-4000-8000-00000000c2ff', p_size => 1.6
  ),
  null::jsonb,
  'Un identifiant inconnu ne rend rien non plus, et ne lève aucune exception'
);

-- Et on va VÉRIFIER CHEZ LE VOISIN, sous son propre compte. Lire la ligne de
-- Sacha depuis le compte qui vient de tenter l'écriture n'aurait rien prouvé :
-- la RLS la cache, la sous-requête aurait rendu `null`, et le test aurait
-- comparé du vide à du vide. C'est le propriétaire qui doit retrouver ses
-- valeurs intactes.
reset role;
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-0000000c2a02',
    'role', 'authenticated',
    'aal', 'aal1'
  )::text,
  true
);

select is(
  (select reading_preferences from public.children
    where id = '00000000-0000-4000-8000-0000000c2c04'),
  '{"size": 1.35, "line": 1.6, "letter": 0.02, "rate": 1.2, "font": "opendyslexic", "theme": "light"}'::jsonb,
  'Et le confort de l''enfant du voisin n''a pas bougé d''un millimètre'
);

reset role;

-- --- G. Un visiteur anonyme ne peut pas appeler la fonction ---------------
set local role anon;
select set_config('request.jwt.claims', json_build_object('role', 'anon')::text, true);

select throws_ok(
  $$select public.set_reading_preferences(
      '00000000-0000-4000-8000-0000000c2c01', p_size => 1.6
    )$$,
  '42501',
  null,
  'Un visiteur anonyme ne peut pas appeler set_reading_preferences'
);

reset role;

select * from finish();
rollback;
