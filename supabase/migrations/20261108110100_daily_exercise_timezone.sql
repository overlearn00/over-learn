-- L'EXERCICE DU JOUR SUIT LE FUSEAU DE LA FAMILLE (relecture de la design v1).
--
-- LE DÉFAUT. `daily_exercise` prenait le jour avec `(app_now(parent))::date`,
-- c'est-à-dire dans le fuseau du SERVEUR — UTC en production. Conséquence : à
-- partir d'une heure du matin en France (minuit UTC + 1 h d'hiver, deux en
-- été), l'exercice du jour changeait alors que la journée de l'enfant n'était
-- pas finie. Un élève qui travaille à 23 h voyait sa matière changer sous ses
-- yeux en passant minuit, et un compte de test décalé ne tombait jamais sur
-- la même journée que sa série.
--
-- `child_streak` faisait déjà le bon calcul : le jour se prend dans le fuseau
-- de la famille (`parents.timezone`, Europe/Paris par défaut). Les deux
-- doivent voir la MÊME journée — ils sont affichés l'un à côté de l'autre sur
-- l'accueil de l'élève.
--
-- L'heure, elle, continue de venir d'`app_now` : c'est ce qui rend l'exercice
-- du jour observable depuis un compte de test décalé.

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
  v_timezone text;
  v_today date;
  v_seconds integer := public.app_setting_int('daily_exercise_seconds_per_item', 90);
  v_subject text;
  v_count integer;
begin
  select c.parent_id, c.level_code, coalesce(p.timezone, 'Europe/Paris')
    into v_parent_id, v_level, v_timezone
    from public.children as c
    join public.parents as p on p.id = c.parent_id
   where c.id = p_child_id;

  if v_parent_id is null or v_parent_id is distinct from auth.uid() then
    raise exception 'Profil enfant inconnu ou hors de ce compte.' using errcode = 'OL010';
  end if;

  -- Le jour de la FAMILLE, pas celui du serveur. Même calcul que child_streak.
  v_today := (public.app_now(v_parent_id) at time zone v_timezone)::date;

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
  'Matière, nombre de questions et durée de l''exercice du jour. Jour pris sur l''heure applicative ET dans le fuseau de la famille, comme child_streak.';

revoke execute on function public.daily_exercise(uuid) from public, anon;
grant execute on function public.daily_exercise(uuid) to authenticated;
