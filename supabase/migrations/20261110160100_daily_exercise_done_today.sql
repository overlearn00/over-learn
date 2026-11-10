-- « L'EXERCICE DU JOUR EST FAIT » : la base le dit, l'écran l'affiche.
--
-- Demande de la revue de la phase D, point 5d : une fois la série du jour
-- terminée, l'accueil continuait de proposer « Exercice du jour · Commencer »
-- comme si rien n'avait eu lieu. L'élève qui vient de finir n'a aucun retour,
-- et celui qui veut en refaire une ne sait pas que c'en est une autre.
--
-- POURQUOI EN SQL ET NON DANS L'ÉCRAN. « Aujourd'hui » n'est pas une évidence :
-- c'est le jour de la FAMILLE (`parents.timezone`), pris sur l'HEURE
-- APPLICATIVE (`app_now`), donc décalable pour un compte de test. Calculé dans
-- Next, ce jour serait celui du serveur — UTC en production — et il faudrait
-- l'écrire une deuxième fois pour iOS et une troisième pour Android. La
-- fonction qui choisit la matière du jour sait déjà quel jour on est : c'est
-- elle qui doit répondre.
--
-- `done_today` = l'enfant a TERMINÉ au moins une série d'entraînement
-- aujourd'hui, avec au moins une réponse. Une série ouverte puis fermée sans
-- rien répondre ne compte pas : ce serait annoncer un travail qui n'a pas eu
-- lieu. `available` ne change pas de sens — il y a toujours une matière à
-- proposer, et c'est elle que l'écran offre comme série SUIVANTE.
--
-- Le corps est repris tel quel de `20261108110100_daily_exercise_timezone.sql`,
-- y compris le `now()` de la porte de publication : une publication est
-- GLOBALE, et un compte de test décalé ne doit pas répondre à un exercice que
-- personne ne voit encore (même raison que publish_at_visibility.sql).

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
  v_done boolean;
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

  -- Série d'entraînement terminée aujourd'hui, avec au moins une réponse.
  select exists (
           select 1
             from public.attempt_sessions as s
            where s.child_id = p_child_id
              and s.kind = 'practice'
              and s.ended_at is not null
              and (s.started_at at time zone v_timezone)::date = v_today
              and exists (
                    select 1
                      from public.attempts as a
                     where a.session_id = s.id
                       and a.outcome = 'answered'
                  )
         )
    into v_done;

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
    return jsonb_build_object('available', false, 'day', v_today, 'done_today', v_done);
  end if;

  return jsonb_build_object(
    'available', true,
    'day', v_today,
    'done_today', v_done,
    'subject_code', v_subject,
    'item_count', v_count,
    -- Arrondi à la minute SUPÉRIEURE : annoncer 7 min pour 7 min 30 est une
    -- petite promesse non tenue, et un enfant les remarque.
    'minutes', greatest(1, ceil((v_count * v_seconds)::numeric / 60)::integer)
  );
end;
$fn$;

comment on function public.daily_exercise is
  'Matière, nombre de questions et durée de l''exercice du jour, et si une série a déjà été terminée aujourd''hui. Jour pris sur l''heure applicative ET dans le fuseau de la famille, comme child_streak.';

revoke execute on function public.daily_exercise(uuid) from public, anon;
grant execute on function public.daily_exercise(uuid) to authenticated;
