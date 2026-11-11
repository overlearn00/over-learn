-- UNE RECHERCHE DE FAMILLE SANS RÉSULTAT LAISSE UNE TRACE, SANS L'ADRESSE.
--
-- Défaut relevé à la recette manuelle du 11 novembre 2026 (n° 20). La
-- consultation d'un dossier famille est tracée — savoir qui a regardé quel
-- dossier est le minimum quand il s'agit de familles. Mais une recherche qui ne
-- trouve rien ne laissait RIEN : on pouvait éprouver cent adresses, apprendre
-- lesquelles appartiennent à un compte, et le journal restait vide.
--
-- CE QU'ON ÉCRIT, ET CE QU'ON N'ÉCRIT PAS. On écrit QUE la recherche a eu lieu,
-- par QUI, et QUAND. On n'écrit PAS l'adresse cherchée. Le journal deviendrait
-- sinon un registre d'adresses de gens qui ne sont pas clients — exactement la
-- donnée personnelle que la table s'interdit de porter depuis sa création
-- (« jamais de donnée personnelle : des statuts, des clés de réglage, des
-- rôles — pas des prénoms d'enfants ni des adresses »).
--
-- Ce qu'on veut pouvoir constater n'est pas « quelle adresse », c'est « cent
-- recherches en dix minutes par le même compte ». Le compte suffit pour ça.
--
-- `entity_id` devient facultatif : une recherche sans résultat ne désigne
-- AUCUNE ligne. Lui inventer un identifiant — un tiret, un zéro — serait une
-- donnée fausse dans un journal, c'est-à-dire pire que pas de donnée.

alter table public.admin_audit_log alter column entity_id drop not null;

comment on column public.admin_audit_log.entity_id is
  'La ligne visée, quand le geste en vise une. NULL pour un geste qui ne désigne rien — une recherche de famille sans résultat, par exemple.';

create or replace function public.record_audit(
  p_action text,
  p_entity_type text,
  p_entity_id text,
  p_details jsonb default null
)
returns void
language sql
security definer
set search_path = ''
as $fn$
  insert into public.admin_audit_log (actor_id, action, entity_type, entity_id, details)
  values (auth.uid(), p_action, p_entity_type, nullif(btrim(coalesce(p_entity_id, '')), ''), p_details)
$fn$;

revoke execute on function public.record_audit(text, text, text, jsonb)
  from public, anon, authenticated;

-- --------------------------------------------------------------------------
create or replace function public.find_family(p_email text)
returns jsonb
language plpgsql
-- VOLATILE, et c'est important : cette fonction ÉCRIT (elle inscrit la
-- consultation au journal). Déclarée `stable`, PostgREST l'exposerait en GET
-- et l'exécuterait dans une transaction en LECTURE SEULE : l'insertion
-- échouerait, la fonction rendrait une erreur, et l'écran afficherait « aucun
-- compte avec cette adresse » sur un compte qui existe. C'est un test de bout
-- en bout qui l'a montré — en SQL, la même fonction marchait.
volatile
security definer
set search_path = ''
as $fn$
declare
  v_parent_id uuid;
  v_result jsonb;
begin
  if not public.is_staff(array['admin', 'support']::public.staff_role[]) then
    raise exception 'Réservé à l''assistance et à l''administration.' using errcode = 'OL033';
  end if;

  select u.id into v_parent_id
    from auth.users as u
   where lower(u.email) = lower(btrim(p_email))
   limit 1;

  if v_parent_id is null then
    -- Sans identifiant et sans détail : la trace dit qu'une recherche a eu
    -- lieu, pas ce qu'elle cherchait.
    perform public.record_audit('family_search_without_result', 'parent', null, null);
    return null;
  end if;

  select jsonb_build_object(
      'parent_id', p.id,
      'display_name', p.display_name,
      'locale', p.locale,
      'is_test_account', p.is_test_account,
      'created_at', p.created_at,
      'consent_is_current', public.consent_is_current(p.id),
      'subscription_status', coalesce(
        (select s.status::text from public.subscriptions as s where s.parent_id = p.id),
        'none'
      ),
      'children', coalesce(
        (
          select jsonb_agg(
                   jsonb_build_object('first_name', c.first_name, 'level_code', c.level_code)
                   order by c.created_at
                 )
            from public.children as c
           where c.parent_id = p.id
        ),
        '[]'::jsonb
      )
    )
    into v_result
    from public.parents as p
   where p.id = v_parent_id;

  -- La consultation d'un compte client est elle-même un geste tracé : savoir
  -- QUI a regardé QUEL dossier est le minimum quand il s'agit de familles.
  perform public.record_audit('family_viewed', 'parent', v_parent_id::text, null);

  return v_result;
end;
$fn$;

comment on function public.find_family is
  'État d''un compte famille, par adresse exacte. Prénom et niveau des enfants, rien de leur travail. La consultation est tracée, et la recherche sans résultat aussi — sans l''adresse cherchée.';

revoke execute on function public.find_family(text) from public, anon;
grant execute on function public.find_family(text) to authenticated;
