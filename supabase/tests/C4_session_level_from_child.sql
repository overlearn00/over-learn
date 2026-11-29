-- LE NIVEAU D'UNE SÉRIE VIENT DE L'ENFANT, ET UN DÉSACCORD EST REFUSÉ.
--
-- Déplacement S4 du relevé I0, lot 2 du brief « le SQL avant le Swift ».
-- `startSessionAction` lisait `children.level_code` pour le repasser en
-- `p_level_code` : un aller-retour pour rendre à la base ce qu'elle sait déjà,
-- et surtout une valeur que le client POUVAIT FORGER. La fonction vérifiait la
-- filiation de l'enfant, pas l'accord entre l'enfant et le niveau annoncé — et
-- le niveau de la série choisit les exercices posés
-- (`app/enfant/serie/[id]/page.tsx`).
--
-- Ce que ces tests cherchent à casser :
--   * ouvrir une série d'un autre niveau en annonçant ce niveau soi-même ;
--   * laisser une série sans niveau quand l'appelant n'en donne pas, ce qui
--     ferait une série sans exercices ;
--   * remplacer un niveau faux en silence, au lieu de le dire ;
--   * laisser un niveau forgé renseigner sur l'enfant d'une autre famille : le
--     refus de filiation doit tomber AVANT celui du niveau.
begin;
create extension if not exists pgtap with schema extensions;

select plan(9);

-- ------------------------------------------------------------- fixtures
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000c4a01',
   'authenticated', 'authenticated', 'niveau.parent@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000c4a02',
   'authenticated', 'authenticated', 'niveau.autre@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

insert into public.children (id, parent_id, first_name, level_code) values
  ('00000000-0000-4000-8000-0000000c4c01', '00000000-0000-4000-8000-0000000c4a01', 'Awa', 'ce2'),
  -- L'enfant d'une autre famille : le niveau ne doit pas servir à le sonder.
  ('00000000-0000-4000-8000-0000000c4c02', '00000000-0000-4000-8000-0000000c4a02', 'Tom', 'cm2');

-- ------------------------------------------------- le parent, devant l'écran
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', '00000000-0000-4000-8000-0000000c4a01',
    'role', 'authenticated',
    'aal', 'aal1'
  )::text,
  true
);

-- UNE SÉRIE OUVERTE SE RELIT DANS UNE AUTRE INSTRUCTION. `start_attempt_session`
-- écrit la ligne ; un `select ... where id = start_attempt_session(...)` ne la
-- verrait pas, parce que l'instruction lit l'image de la base prise AVANT son
-- propre appel. On garde donc l'identifiant rendu, puis on relit.
create temporary table c4_opened (label text primary key, session_id uuid);

-- ================= 1. SANS NIVEAU : c'est celui de l'enfant qui est écrit
-- Avant ce lot, la série naissait sans niveau quand l'appelant n'en donnait
-- pas — et une série sans niveau ne pose aucun exercice.
insert into c4_opened values (
  'sans_niveau',
  public.start_attempt_session('00000000-0000-4000-8000-0000000c4c01', 'practice')
);

select is(
  (select s.level_code
     from public.attempt_sessions as s
     join c4_opened as o on o.session_id = s.id
    where o.label = 'sans_niveau'),
  'ce2',
  'Aucun niveau fourni : la base lit celui de l''enfant et l''écrit'
);

insert into c4_opened values (
  'matiere_seule',
  public.start_attempt_session('00000000-0000-4000-8000-0000000c4c01', 'practice', 'francais')
);

select is(
  (select s.level_code
     from public.attempt_sessions as s
     join c4_opened as o on o.session_id = s.id
    where o.label = 'matiere_seule'),
  'ce2',
  'Avec une matière mais sans niveau : toujours celui de l''enfant'
);

-- Un champ de formulaire vide n'est pas un niveau : il vaut « tu décides ».
insert into c4_opened values (
  'niveau_vide',
  public.start_attempt_session('00000000-0000-4000-8000-0000000c4c01', 'practice', 'francais', '   ')
);

select is(
  (select s.level_code
     from public.attempt_sessions as s
     join c4_opened as o on o.session_id = s.id
    where o.label = 'niveau_vide'),
  'ce2',
  'Un niveau vide vaut l''absence de niveau, pas un désaccord'
);

-- ================= 2. NIVEAU D'ACCORD : accepté, sans rien changer
select lives_ok(
  $$select public.start_attempt_session(
      '00000000-0000-4000-8000-0000000c4c01', 'practice', 'francais', 'ce2'
    )$$,
  'Un niveau égal à celui de l''enfant est accepté (non-régression du web actuel)'
);

insert into c4_opened values (
  'niveau_accord',
  public.start_attempt_session('00000000-0000-4000-8000-0000000c4c01', 'practice', 'francais', 'ce2')
);

select is(
  (select s.level_code
     from public.attempt_sessions as s
     join c4_opened as o on o.session_id = s.id
    where o.label = 'niveau_accord'),
  'ce2',
  'Et le niveau écrit est bien celui-là'
);

-- ================= 3. NIVEAU DIFFÉRENT : refus explicite (OL069)
-- Pas un remplacement silencieux : un client qui se trompe doit l'apprendre au
-- premier appel, pas le jour où un parent se demande pourquoi son CE2 lit du
-- CM2.
select throws_ok(
  $$select public.start_attempt_session(
      '00000000-0000-4000-8000-0000000c4c01', 'practice', 'francais', 'cm2'
    )$$,
  'OL069',
  null,
  'Un niveau différent de celui de l''enfant est refusé (OL069)'
);

select throws_ok(
  $$select public.start_attempt_session(
      '00000000-0000-4000-8000-0000000c4c01', 'placement', null, 'ce1'
    )$$,
  'OL069',
  null,
  'Y compris sur un test de positionnement : le niveau ne se choisit pas'
);

-- Et rien n'est écrit : le refus est une exception, donc la série n'existe pas.
select is(
  (select count(*)::integer
     from public.attempt_sessions
    where child_id = '00000000-0000-4000-8000-0000000c4c01'
      and level_code is distinct from 'ce2'),
  0,
  'Aucune série d''un autre niveau n''a pu naître pour cet enfant'
);

-- ================= 4. L'ORDRE DES REFUS
-- Un niveau forgé sur l'enfant d'une autre famille doit tomber sur OL010 — le
-- refus de filiation — et jamais sur OL069 : sinon l'écart entre les deux
-- messages dirait à l'appelant si son niveau était le bon, donc le niveau d'un
-- enfant qui ne le regarde pas.
select throws_ok(
  $$select public.start_attempt_session(
      '00000000-0000-4000-8000-0000000c4c02', 'practice', 'francais', 'ce2'
    )$$,
  'OL010',
  null,
  'Sur l''enfant d''une autre famille, c''est la filiation qui refuse, pas le niveau'
);

select * from finish();
rollback;
