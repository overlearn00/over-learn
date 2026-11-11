-- Code parental : confidentialité du haché, changement contrôlé, verrouillage.
--
-- Les enfants utilisent la session de leur parent : ce code est la seule
-- barrière devant l'espace parent. Chaque protection est donc testée en
-- TENTANT de la contourner.
begin;
create extension if not exists pgtap with schema extensions;

select plan(20);

insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, created_at, updated_at,
  confirmation_token, recovery_token, email_change,
  email_change_token_new, email_change_token_current,
  phone_change, phone_change_token, reauthentication_token
) values (
  '00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-00000000ab01',
  'authenticated', 'authenticated', 'parent.verrou@overlearn.test', '', now(), now(),
  '', '', '', '', '', '', '', ''
);

-- Compte de test : permet de faire avancer l'heure applicative et donc de
-- vérifier la fin du verrouillage sans attendre quinze minutes.
update public.parents set is_test_account = true
 where id = '00000000-0000-4000-8000-00000000ab01';

insert into public.app_time_offsets (parent_id, offset_seconds)
values ('00000000-0000-4000-8000-00000000ab01', 0);

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000000ab01', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

-- --- Le haché n'est lisible par personne ----------------------------------
select throws_ok(
  $$select pin_hash from public.parents where id = auth.uid()$$,
  '42501',
  null,
  'Un parent ne peut pas lire le haché de son propre code'
);

select throws_ok(
  $$select * from public.parents where id = auth.uid()$$,
  '42501',
  null,
  'Un select * sur parents est refusé, puisqu''il atteindrait pin_hash'
);

select is(
  (select display_name from public.parents where id = auth.uid()),
  null,
  'Les colonnes non sensibles restent lisibles'
);

-- --- Définir, puis changer le code ----------------------------------------
select is(
  public.set_parent_pin('4721'),
  'ok',
  'Le premier code se définit sans code actuel'
);

-- Appels directs, et non throws_ok : celui-ci s'exécute dans un savepoint
-- annulé, ce qui masquait justement la perte du compteur.
select is(
  public.set_parent_pin('9999'),
  'wrong_current_pin',
  'Changer le code sans donner le code actuel est refusé par un statut'
);

select is(
  public.set_parent_pin('9999', '0000'),
  'wrong_current_pin',
  'Changer le code avec un mauvais code actuel est refusé par un statut'
);

select is(
  public.verify_parent_pin('4721'),
  'ok',
  'Après un changement refusé, l''ancien code reste valable'
);

select is(
  public.set_parent_pin('9999', '4721'),
  'ok',
  'Changer le code avec le bon code actuel fonctionne'
);

-- --- Verrouillage après cinq échecs ---------------------------------------
-- Le changement réussi juste avant a remis le compteur à zéro (c'est voulu) :
-- il faut donc bien CINQ échecs ici pour atteindre le verrou.
-- Les quatre premiers disent « wrong », le CINQUIÈME dit « locked » : c'est
-- l'essai qui verrouille qui l'annonce, et non le suivant (recette du
-- 11 novembre 2026, n° 22).
select ok(
  public.verify_parent_pin('0001') = 'wrong'
    and public.verify_parent_pin('0002') = 'wrong'
    and public.verify_parent_pin('0003') = 'wrong'
    and public.verify_parent_pin('0004') = 'wrong'
    and public.verify_parent_pin('0005') = 'locked',
  'Cinq essais faux échouent sans erreur, et le cinquième annonce le verrou'
);

select throws_ok(
  $$select public.verify_parent_pin('9999')$$,
  'OL001',
  null,
  'Au cinquième échec, la vérification est verrouillée — même avec le bon code'
);

select throws_ok(
  $$select public.set_parent_pin('1111', '9999')$$,
  'OL001',
  null,
  'Pendant le verrouillage, changer le code est également refusé'
);

-- --- Fin du verrouillage, mesurée sur l'heure applicative -----------------
reset role;
update public.app_time_offsets set offset_seconds = 960
 where parent_id = '00000000-0000-4000-8000-00000000ab01';

set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000000ab01', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select is(
  public.verify_parent_pin('9999'),
  'ok',
  'Seize minutes plus tard, le bon code est de nouveau accepté'
);

-- Une vérification réussie remet le compteur à zéro. Lecture en tant que
-- postgres : le parent ne voit pas cette table, il compterait 0 dans tous les
-- cas et le test ne prouverait rien. On pose d'abord un échec à effacer.
select is(public.verify_parent_pin('0000'), 'wrong', 'Un échec à effacer est posé');

reset role;
select is(
  (select failed_count from public.parent_pin_attempts
    where parent_id = '00000000-0000-4000-8000-00000000ab01'),
  1,
  'Cet échec est bien enregistré'
);
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000000ab01', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

select is(public.verify_parent_pin('9999'), 'ok', 'Le bon code est accepté');

reset role;
select is(
  (select count(*)::int from public.parent_pin_attempts
    where parent_id = '00000000-0000-4000-8000-00000000ab01'),
  0,
  'Une vérification réussie efface les échecs enregistrés'
);
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000000ab01', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

-- --- Le contournement corrigé : forcer le code par set_parent_pin ----------
-- Cinq mauvais codes actuels doivent armer le verrou exactement comme cinq
-- vérifications ratées. Le compte est ensuite bloqué, même avec le bon code.
select is(
  public.set_parent_pin('1111', '0001'),
  'wrong_current_pin',
  'Premier mauvais code via set_parent_pin : statut, pas d''exception'
);

reset role;
select is(
  (select failed_count from public.parent_pin_attempts
    where parent_id = '00000000-0000-4000-8000-00000000ab01'),
  1,
  'L''échec passé par set_parent_pin est bien enregistré'
);
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '00000000-0000-4000-8000-00000000ab01', 'role', 'authenticated', 'aal', 'aal2')::text,
  true
);

-- Le cinquième relaie « locked » : changer son code en se trompant cinq fois
-- verrouille aussi, et doit le dire aussi (recette du 11 novembre 2026, n° 22).
select ok(
  public.set_parent_pin('1111', '0002') = 'wrong_current_pin'
    and public.set_parent_pin('1111', '0003') = 'wrong_current_pin'
    and public.set_parent_pin('1111', '0004') = 'wrong_current_pin'
    and public.set_parent_pin('1111', '0005') = 'locked',
  'Quatre autres mauvais codes via set_parent_pin, le dernier annonce le verrou'
);

select throws_ok(
  $$select public.verify_parent_pin('9999')$$,
  'OL001',
  null,
  'Après cinq échecs via set_parent_pin, le compte est verrouillé même avec le bon code'
);

select * from finish();
rollback;
