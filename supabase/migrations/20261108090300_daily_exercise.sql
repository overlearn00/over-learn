-- L'EXERCICE DU JOUR (design v1).
--
-- Les maquettes mettent au centre de l'accueil une carte « Exercice du jour » :
-- une matière, un nombre de questions, une durée, un bouton « Commencer ». Rien
-- de tel n'existait : l'accueil renvoyait vers un choix de matière.
--
-- POURQUOI LA RÈGLE EST EN BASE. « Quel exercice aujourd'hui » est une règle
-- métier, et le web, iOS et Android doivent proposer LE MÊME. Écrite côté web,
-- elle ne s'appliquerait qu'à un client sur trois — et un enfant qui ouvre
-- l'app sur le téléphone puis sur l'ordinateur verrait deux « exercices du
-- jour » différents le même jour.
--
-- COMMENT LA MATIÈRE EST CHOISIE. Pas au hasard, et pas « toujours la
-- première » :
--
--   1. on ne retient que les matières qui ont des exercices JOUABLES au niveau
--      de l'enfant ;
--   2. parmi elles, celle que l'enfant a travaillée le moins récemment passe
--      devant. C'est la règle la plus utile : elle fait tourner les trois
--      matières sans jamais proposer un écran vide ;
--   3. à égalité, l'ordre d'affichage des matières tranche — donc le résultat
--      est stable d'un appel à l'autre dans la même journée.
--
-- LE JOUR est celui de `app_now(parent_id)`, jamais celui de `now()` : un
-- compte de test décalé doit voir changer son exercice du jour quand on avance
-- son horloge. C'est tout l'objet du décalage.

insert into public.app_settings (key, value, description, editor) values
  ('daily_exercise_seconds_per_item', '90',
   'Durée annoncée par question, en secondes. Sert à afficher « environ N min » sur la carte de l''accueil. Sous 20 s la promesse est intenable ; au-delà de 5 min ce n''est plus un exercice du jour.',
   '{"kind":"int","min":20,"max":300,"group":"exercices"}')
on conflict (key) do nothing;

create or replace function public.daily_exercise(p_child_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_parent_id uuid;
  v_level text;
  v_today date;
  v_seconds integer := public.app_setting_int('daily_exercise_seconds_per_item', 90);
  v_subject text;
  v_count integer;
begin
  select c.parent_id, c.level_code into v_parent_id, v_level
    from public.children as c where c.id = p_child_id;

  if v_parent_id is null or v_parent_id is distinct from auth.uid() then
    raise exception 'Profil enfant inconnu ou hors de ce compte.' using errcode = 'OL010';
  end if;

  v_today := (public.app_now(v_parent_id))::date;

  with jouables as (
    select s.code,
           s.sort_order,
           count(e.id) as items
      from public.subjects as s
      join public.exercises as e
        on e.subject_code = s.code
       and e.level_code = v_level
       and e.status = 'published'
       and (e.publish_at is null or e.publish_at <= now())
       and e.type in ('reformulation', 'comprehension')
     where s.is_active
     group by s.code, s.sort_order
    having count(e.id) > 0
  ),
  derniere_fois as (
    select a.subject_code,
           max(a.started_at) as vue_le
      from public.attempt_sessions as a
     where a.child_id = p_child_id
       and a.subject_code is not null
     group by a.subject_code
  )
  select j.code, j.items::integer
    into v_subject, v_count
    from jouables as j
    left join derniere_fois as d on d.subject_code = j.code
   -- `nulls first` : une matière jamais ouverte passe devant toutes les autres.
   order by d.vue_le asc nulls first, j.sort_order asc
   limit 1;

  if v_subject is null then
    -- Honnête plutôt que vide : l'écran doit pouvoir dire « rien aujourd'hui »
    -- au lieu d'afficher une carte qui mène à une page sans question.
    return jsonb_build_object('available', false, 'day', v_today);
  end if;

  return jsonb_build_object(
    'available', true,
    'day', v_today,
    'subject_code', v_subject,
    'item_count', v_count,
    -- Arrondi à la minute SUPÉRIEURE : annoncer 7 min pour 7 min 30 est une
    -- petite promesse non tenue, et un enfant les remarque.
    'minutes', greatest(1, ceil((v_count * v_seconds)::numeric / 60)::integer)
  );
end;
$fn$;

comment on function public.daily_exercise is
  'Matière, nombre de questions et durée de l''exercice du jour pour cet enfant. Jour pris sur l''heure applicative.';

revoke execute on function public.daily_exercise(uuid) from public, anon;
grant execute on function public.daily_exercise(uuid) to authenticated;
