-- LE MESSAGE DE L'AVATAR NE DATE PAS DE LA VEILLE.
--
-- Défaut relevé au contrôle de la phase D : la bulle de l'accueil disait
-- encore « Bravo ! Tu viens de gagner un badge. » des heures — des jours — après
-- le badge. L'écran lisait le dernier message sans réponse, quel que soit son
-- âge, et « tu viens de » devenait faux à mesure qu'il restait affiché.
--
-- LA RÈGLE : un message n'est montré que le JOUR DE LA FAMILLE où il a été
-- posé. Le reste du temps, la bulle porte un message neutre.
--
-- POURQUOI EN SQL. « Le jour de la famille » est le jour pris dans son fuseau
-- (`parents.timezone`), sur l'HEURE APPLICATIVE (`app_now`) pour qu'un compte de
-- test décalé l'observe. Calculé dans Next, ce serait le jour du serveur — UTC en
-- production — et iOS et Android devraient le réécrire. C'est le même calcul que
-- `child_streak` et `daily_exercise`, et c'est ici qu'il doit vivre.
--
-- La fonction rend TOUJOURS un message à afficher, neutre compris : le choix est
-- entièrement en base, l'écran ne décide de rien. Aucun `now()` : `shown_at` est
-- déjà posé sur `app_now` par `push_avatar_message`, et « aujourd'hui » aussi.

create or replace function public.avatar_message_today(p_child_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_parent_id uuid;
  v_timezone text;
  v_today date;
  v_message record;
begin
  select c.parent_id, coalesce(p.timezone, 'Europe/Paris')
    into v_parent_id, v_timezone
    from public.children as c
    join public.parents as p on p.id = c.parent_id
   where c.id = p_child_id;

  if v_parent_id is null or v_parent_id is distinct from auth.uid() then
    raise exception 'Profil enfant inconnu ou hors de ce compte.' using errcode = 'OL010';
  end if;

  v_today := (public.app_now(v_parent_id) at time zone v_timezone)::date;

  select m.message_key, m.params
    into v_message
    from public.avatar_messages as m
   where m.child_id = p_child_id
     and m.reply_choice is null
     and (m.shown_at at time zone v_timezone)::date = v_today
   order by m.shown_at desc
   limit 1;

  if v_message is null or v_message.message_key is null then
    return jsonb_build_object('key', 'avatar.message.neutral', 'params', '{}'::jsonb);
  end if;

  return jsonb_build_object('key', v_message.message_key, 'params', v_message.params);
end;
$fn$;

comment on function public.avatar_message_today is
  'Message à mettre dans la bulle de l''avatar : le dernier message sans réponse posé le jour de la famille (fuseau + heure applicative), sinon un message neutre. Le choix est en base, l''écran ne décide de rien.';

revoke execute on function public.avatar_message_today(uuid) from public, anon, authenticated;
grant execute on function public.avatar_message_today(uuid) to authenticated;
