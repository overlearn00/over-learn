-- PHASE F : LA SYNTAXE DES TEXTES, LES QUESTIONS FRÉQUENTES, LA COUVERTURE.
--
-- Ces tests cherchent à faire ce que la base doit refuser :
--   * enregistrer un texte d'interface dont les accolades s'afficheraient
--     brutes sur l'écran d'un enfant (OL061, OL062, OL063) ;
--   * supprimer un texte d'interface et voir la suppression ANNULÉE EN SILENCE
--     (le défaut corrigé en phase F : un trigger BEFORE DELETE qui rendait
--     NEW, donc NULL) ;
--   * lire une question fréquente en brouillon sans être de l'équipe ;
--   * écrire ou réordonner la FAQ en étant visiteur ou parent ;
--   * publier une question sans texte français ;
--   * voir, par `content_coverage()`, du contenu qu'on n'a pas le droit de
--     lire.
begin;
create extension if not exists pgtap with schema extensions;

select plan(45);

-- ------------------------------------------------------------- fixtures
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000b5a01',
   'authenticated', 'authenticated', 'b5.parent@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000b5a02',
   'authenticated', 'authenticated', 'b5.editeur@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', ''),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-0000000b5a03',
   'authenticated', 'authenticated', 'b5.admin@overlearn.test', '', now(), now(),
   '', '', '', '', '', '', '', '');

insert into public.staff_members (user_id, role) values
  ('00000000-0000-4000-8000-0000000b5a02', 'editor'),
  ('00000000-0000-4000-8000-0000000b5a03', 'admin');

insert into public.faq_items (question, answer, sort_order, status) values
  ('{"fr": "B5 publiée"}', '{"fr": "Oui"}', 500, 'published'),
  ('{"fr": "B5 brouillon"}', '{"fr": "Pas encore"}', 510, 'draft');

-- ======================================================================
-- 1. LA SYNTAXE ICU, FONCTION PURE
-- ======================================================================
select is(
  public.icu_message_error('Bonjour {prenom}'),
  null,
  'Un trou simple est valide'
);

select is(
  public.icu_message_error('{count, plural, one {# question} other {# questions}}'),
  null,
  'Un pluriel complet est valide'
);

select is(
  public.icu_message_error('{count, plural, =0 {rien} one {# page} other {# pages}}'),
  null,
  'Une valeur exacte =0 est valide'
);

select is(
  public.icu_message_error('Un texte sans accolade'),
  null,
  'Un texte sans accolade est valide'
);

select is(
  public.icu_message_error('Il manque {prenom'),
  'braces',
  'Une accolade ouvrante sans fermante est refusée'
);

select is(
  public.icu_message_error('Une fermante seule }'),
  'braces',
  'Une accolade fermante sans ouvrante est refusée'
);

select is(
  public.icu_message_error('{count, plural, one {# question}}'),
  'plural',
  'Un pluriel sans branche other est refusé'
);

select is(
  public.icu_message_error('{count, plural, autre {x} other {y}}'),
  'plural',
  'Un sélecteur inconnu est refusé'
);

select is(
  public.icu_message_error('{prenom du parent}'),
  'placeholder',
  'Un trou qui n''est pas un nom simple est refusé'
);

select is(
  public.icu_message_error('{genre, select, m {il} other {elle}}'),
  'placeholder',
  'Un format que le produit n''implémente pas est refusé'
);

select is(
  public.icu_message_error('{count, plural, one {# {quoi}} other {# {quoi}}}'),
  null,
  'Un trou imbriqué dans une branche est valide'
);

-- ======================================================================
-- 2. LE CORPUS LIVRÉ PASSE SA PROPRE RÈGLE
-- ======================================================================
select is(
  (select count(*)::int from public.ui_strings
    where public.icu_message_error(value) is not null),
  0,
  'Aucun texte livré ne serait refusé par la règle'
);

-- ======================================================================
-- 3. LA GARDE À L'ÉCRITURE (un éditeur)
-- ======================================================================
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000b5a02', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select lives_ok(
  $$insert into public.ui_strings (key, lang, value)
    values ('b5.ok', 'fr', '{count, plural, one {# point} other {# points}}')$$,
  'Un éditeur enregistre un pluriel bien formé'
);

select throws_ok(
  $$insert into public.ui_strings (key, lang, value) values ('b5.braces', 'fr', 'Bonjour {prenom')$$,
  'OL061',
  null,
  'Des accolades déséquilibrées sont refusées (OL061)'
);

select throws_ok(
  $$insert into public.ui_strings (key, lang, value)
    values ('b5.plural', 'fr', '{count, plural, one {# point}}')$$,
  'OL062',
  null,
  'Un pluriel sans branche other est refusé (OL062)'
);

select throws_ok(
  $$insert into public.ui_strings (key, lang, value)
    values ('b5.hole', 'fr', 'Bonjour {prenom du parent}')$$,
  'OL063',
  null,
  'Un trou qui n''est pas un nom simple est refusé (OL063)'
);

-- La garde vaut aussi pour une MODIFICATION : c'est le geste le plus fréquent
-- en administration, et celui que le trigger doit tenir en premier.
select throws_ok(
  $$update public.ui_strings set value = 'Cassé {' where key = 'b5.ok' and lang = 'fr'$$,
  'OL061',
  null,
  'Une modification fautive est refusée comme une création'
);

-- ======================================================================
-- 3bis. LES NOMS DES TROUS, CONTRE LEUR RÉFÉRENCE (audit de la PR 22)
-- ======================================================================
-- `{prenon}` est bien FORMÉ : la garde de syntaxe ne peut pas l'attraper. Ce
-- qui le dit faux, c'est la référence — le français de la même clé, ou la
-- valeur précédente quand on corrige le français.
select is(
  public.icu_placeholder_names('Salut {prenom}, {count, plural, one {# page de {titre}} other {# pages de {titre}}}'),
  array['count', 'prenom', 'titre'],
  'Les noms employés sont rendus, le nom du pluriel compris'
);

select lives_ok(
  $$insert into public.ui_strings (key, lang, value)
    values ('b5.noms', 'fr', 'Salut {prenom}, tu as {count, plural, one {# point} other {# points}}')$$,
  'Une clé française neuve n''a pas de référence : elle passe'
);

select throws_ok(
  $$insert into public.ui_strings (key, lang, value)
    values ('b5.noms', 'en', 'Hi {prenon}, you have {count, plural, one {# point} other {# points}}')$$,
  'OL063',
  null,
  'Une traduction qui emploie un nom inconnu du français est refusée'
);

-- L'ORDRE n'est pas une faute : une langue place ses trous où sa grammaire le
-- veut.
select lives_ok(
  $$insert into public.ui_strings (key, lang, value)
    values ('b5.noms', 'en', '{count, plural, one {# point} other {# points}} for you, {prenom}')$$,
  'Les mêmes noms dans un autre ordre sont acceptés'
);

-- Un nom en MOINS est permis : « Bonjour » sans prénom reste une phrase juste,
-- et rien ne s'affiche de cassé.
select lives_ok(
  $$update public.ui_strings set value = 'Hello there' where key = 'b5.noms' and lang = 'en'$$,
  'Une traduction qui emploie moins de trous est acceptée'
);

select throws_ok(
  $$update public.ui_strings
       set value = 'Salut {prenon}, tu as {count, plural, one {# point} other {# points}}'
     where key = 'b5.noms' and lang = 'fr'$$,
  'OL063',
  null,
  'Une modification du français qui introduit un nom nouveau est refusée'
);

-- Le NOM DU PLURIEL compte comme un nom : une faute sur lui laisserait le bloc
-- entier à l'écran, accolades comprises.
select throws_ok(
  $$update public.ui_strings
       set value = 'Salut {prenom}, tu as {compte, plural, one {# point} other {# points}}'
     where key = 'b5.noms' and lang = 'fr'$$,
  'OL063',
  null,
  'Le nom d''un pluriel est tenu comme les autres'
);

-- Et le français reste modifiable tant qu'il n'invente rien.
select lives_ok(
  $$update public.ui_strings
       set value = 'Bravo {prenom} ! {count, plural, one {# point} other {# points}}'
     where key = 'b5.noms' and lang = 'fr'$$,
  'Le français se corrige librement avec les mêmes noms'
);

select is(
  (select count(*)::int
     from public.ui_strings as s
     join public.ui_strings as f on f.key = s.key and f.lang = 'fr'
    where s.lang <> 'fr'
      and exists (
        select 1 from unnest(public.icu_placeholder_names(s.value)) as n
         where not (n = any (public.icu_placeholder_names(f.value)))
      )),
  0,
  'Aucune traduction livrée n''emploie un trou absent de son français'
);

-- ======================================================================
-- 4. UN TEXTE D'INTERFACE SE SUPPRIME VRAIMENT, PAR UNE MIGRATION
-- ======================================================================
-- Avant la phase F, ce DELETE répondait « DELETE 0 » sans rien supprimer et
-- sans rien dire : `ui_strings_role_guard` rendait NEW sur un DELETE, donc
-- NULL, et un trigger BEFORE qui rend NULL annule l'opération.
--
-- Aucun écran ne supprime un texte, et un éditeur n'en a plus le droit (ADR 0096) :
-- ce sont les migrations qui retirent une clé.
select throws_ok(
  $$delete from public.ui_strings where key = 'b5.ok' and lang = 'fr'$$,
  '42501',
  null,
  'Un éditeur ne supprime pas un texte d''interface'
);

reset role;
delete from public.ui_strings where key = 'b5.ok' and lang = 'fr';
set local role authenticated;

select is(
  (select count(*)::int from public.ui_strings where key = 'b5.ok'),
  0,
  'Une migration le supprime, et la ligne disparaît vraiment'
);

-- ======================================================================
-- 5. LES QUESTIONS FRÉQUENTES — un éditeur
-- ======================================================================
select is(
  (select count(*)::int from public.faq_items where question ->> 'fr' like 'B5 %'),
  2,
  'Un éditeur voit la question publiée ET le brouillon'
);

select throws_ok(
  $$insert into public.faq_items (question, answer) values ('{"en": "No French"}', '{"fr": "x"}')$$,
  '23514',
  null,
  'Une question sans texte français est refusée'
);

select lives_ok(
  $$insert into public.faq_items (question, answer, sort_order)
    values ('{"fr": "B5 ajoutée"}', '{"fr": "Oui"}', 520)$$,
  'Un éditeur ajoute une question'
);

-- Le journal n'est lisible que par un ADMINISTRATEUR (politique
-- `admin_audit_log_read_admin`) : la vérification change donc de rôle. Un
-- éditeur qui compterait ici lirait zéro, et le test passerait pour une
-- absence de trace alors qu'il s'agit d'un refus de lecture.
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000b5a03', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

-- Sur CETTE question, et non sur toutes : les six questions déplacées par la
-- migration sont elles aussi inscrites au journal, ce qui est voulu.
select is(
  (select count(*)::int from public.admin_audit_log
    where action = 'faq_created'
      and entity_type = 'faq_item'
      and details ->> 'question' = 'B5 ajoutée'),
  1,
  'La création est inscrite au journal, par le trigger'
);

select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000b5a02', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

-- L'ORDRE : « monter » échange avec la voisine du dessus.
select public.move_faq_item(
  (select id from public.faq_items where question ->> 'fr' = 'B5 ajoutée'),
  'up'
);

select is(
  (select f.sort_order from public.faq_items as f where f.question ->> 'fr' = 'B5 ajoutée'),
  510,
  'Monter une question prend le rang de sa voisine du dessus'
);

select is(
  (select f.sort_order from public.faq_items as f where f.question ->> 'fr' = 'B5 brouillon'),
  520,
  'La voisine descend d''autant : les deux rangs sont échangés'
);

-- Déjà en haut : rien ne bouge, et ce n'est pas une erreur. Une exception ici
-- obligerait l'écran à masquer le bouton selon la position — donc à recalculer
-- en TypeScript ce que la base sait déjà.
select lives_ok(
  $$select public.move_faq_item(
      (select id from public.faq_items order by sort_order, id limit 1), 'up')$$,
  'Monter la première question ne lève rien'
);

-- La suppression passe par `delete_content`, qui vérifie d'abord que la
-- question n'a jamais été publiée. Le chemin direct est fermé, même à l'équipe.
select throws_ok(
  $$delete from public.faq_items where question ->> 'fr' = 'B5 ajoutée'$$,
  '42501',
  null,
  'Un éditeur ne supprime pas une question directement dans la table'
);

select lives_ok(
  $$select public.delete_content(
      'faq_item', (select id from public.faq_items where question ->> 'fr' = 'B5 ajoutée'))$$,
  'Un éditeur supprime un brouillon de question par la fonction'
);

select is(
  (select count(*)::int from public.faq_items where question ->> 'fr' = 'B5 ajoutée'),
  0,
  'La question est vraiment partie, sans le droit direct'
);

-- ======================================================================
-- 6. LES QUESTIONS FRÉQUENTES — un parent, puis un visiteur
-- ======================================================================
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000b5a01', 'role', 'authenticated')::text,
  true
);

select is(
  (select count(*)::int from public.faq_items where question ->> 'fr' like 'B5 %'),
  1,
  'Un parent ne voit que la question publiée'
);

select throws_ok(
  $$insert into public.faq_items (question, answer) values ('{"fr": "Parent"}', '{"fr": "x"}')$$,
  '42501',
  null,
  'Un parent n''écrit pas de question fréquente'
);

select throws_ok(
  $$select public.move_faq_item(
      (select id from public.faq_items order by sort_order limit 1), 'up')$$,
  'OL033',
  null,
  'Un parent ne réordonne pas la FAQ'
);

set local role anon;
select set_config('request.jwt.claims', '{"role": "anon"}', true);

select is(
  (select count(*)::int from public.faq_items where question ->> 'fr' like 'B5 %'),
  1,
  'Un visiteur ne voit que la question publiée'
);

select throws_ok(
  $$insert into public.faq_items (question, answer) values ('{"fr": "Visiteur"}', '{"fr": "x"}')$$,
  '42501',
  null,
  'Un visiteur n''écrit pas de question fréquente'
);

-- ======================================================================
-- 7. LA COUVERTURE NE MONTRE PAS CE QU'ON N'A PAS LE DROIT DE LIRE
-- ======================================================================
-- `content_coverage()` est en `security invoker` : la RLS s'applique. Un PARENT
-- ne voit que du contenu publié, donc ses comptes « en préparation » valent
-- zéro — même si la base en contient. (Un visiteur, lui, n'a pas le droit
-- d'exécuter la fonction : la grille est un écran d'équipe.)
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-0000000b5a01', 'role', 'authenticated')::text,
  true
);
select is(
  (select coalesce(sum(c.draft_exercises + c.draft_resources), 0)::int
     from public.content_coverage() as c),
  0,
  'Pour un visiteur, la grille ne compte aucun contenu en préparation'
);

select ok(
  (select count(*) from public.content_coverage()) > 0,
  'La grille rend une case par couple matière active / niveau actif'
);

select * from finish();
rollback;
