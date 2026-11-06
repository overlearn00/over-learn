-- LES BADGES DEVIENNENT DES DONNÉES.
--
-- Avant : une table de badges sans condition. La règle « 50 bonnes réponses »
-- aurait vécu dans du code, donc chaque nouveau badge aurait demandé une
-- migration et un déploiement — à Aïda, qui n'est pas développeuse.
--
-- Après : la condition est un JSONB validé par un schéma versionné, et une
-- fonction SQL l'évalue. Ajouter un badge devient un INSERT depuis
-- l'administration.
--
-- Le type de règle est fermé DES DEUX CÔTÉS : le schéma JSON refuse un type
-- inconnu à l'écriture, et la fonction ne saurait pas l'évaluer. Ajouter un
-- type demande donc les deux, et c'est voulu : un badge accepté en base mais
-- jamais gagné serait pire qu'un badge absent — personne ne comprendrait
-- pourquoi il ne tombe jamais.

alter table public.badges
  add column rule jsonb,
  add column rule_schema_version integer not null default 1;

alter table public.badges
  add constraint badges_rule_matches_schema
    check (rule is null or extensions.jsonb_matches_schema(
             public.content_schema('badge-rule', rule_schema_version)::json,
             rule)),
  add constraint badges_rule_schema_known
    check (public.content_schema('badge-rule', rule_schema_version) is not null);

comment on column public.badges.rule is
  'Condition d''obtention, en données. NULL = badge décoratif, jamais attribué automatiquement.';

-- --------------------------------------------------------- badges obtenus
create table public.student_badges (
  child_id uuid not null references public.children (id) on delete cascade,
  badge_code text not null references public.badges (code) on update cascade on delete cascade,
  awarded_at timestamptz not null,
  primary key (child_id, badge_code)
);

comment on table public.student_badges is
  'Badges gagnés. Écrits par la base uniquement : un client qui s''en accorderait viderait le geste de son sens.';

create index student_badges_child_idx on public.student_badges (child_id, awarded_at desc);

alter table public.student_badges enable row level security;

revoke all on public.student_badges from public, anon, authenticated;
grant select on public.student_badges to authenticated;

-- Un parent lit les badges de SES enfants. L'enfant joue dans la session de
-- son parent : c'est la même lecture.
create policy student_badges_read_own on public.student_badges
  for select to authenticated
  using (
    exists (
      select 1 from public.children as c
       where c.id = student_badges.child_id
         and c.parent_id = auth.uid()
    )
  );

-- ------------------------------------------------- évaluation d'une règle
-- Pourquoi une fonction et non une vue : chaque type de règle demande une
-- requête différente, et une vue unique les mélangerait toutes à chaque
-- lecture. Ici, on n'évalue que ce qui est demandé.
create or replace function public.badge_rule_is_met(p_child_id uuid, p_rule jsonb)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_type text := p_rule ->> 'type';
  v_count integer;
  v_answered integer;
  v_correct integer;
begin
  if p_rule is null then
    return false;
  end if;

  -- --- Un nombre de bonnes réponses --------------------------------------
  if v_type = 'correct_answers' then
    select count(*)
      into v_count
      from public.attempts as a
      join public.exercises as e on e.id = a.exercise_id
     where a.child_id = p_child_id
       and a.is_correct
       -- « sans aide » exclut les réponses obtenues avec un indice, même si
       -- elles restent justes par ailleurs. C'est tout l'intérêt du badge.
       and (coalesce((p_rule ->> 'without_hints')::boolean, false) = false or a.hints_used = 0)
       and (p_rule ->> 'subject_code' is null or e.subject_code = p_rule ->> 'subject_code');

    return v_count >= (p_rule ->> 'count')::integer;
  end if;

  -- --- Des jours d'affilée ------------------------------------------------
  -- Les dates comparées sont celles POSÉES sur les tentatives, donc l'heure
  -- applicative du compte. Un compte de test décalé peut ainsi simuler une
  -- série de sept jours sans attendre une semaine.
  if v_type = 'streak_days' then
    with jours as (
      select distinct (a.answered_at at time zone 'UTC')::date as jour
        from public.attempts as a
       where a.child_id = p_child_id
         and a.answered_at is not null
    ),
    series as (
      select jour,
             -- Jours consécutifs : la différence entre la date et son rang est
             -- constante à l'intérieur d'une même série.
             jour - (row_number() over (order by jour))::integer as groupe
        from jours
    )
    select max(longueur)
      into v_count
      from (select count(*) as longueur from series group by groupe) as s;

    return coalesce(v_count, 0) >= (p_rule ->> 'count')::integer;
  end if;

  -- --- Un taux de réussite dans une matière -------------------------------
  if v_type = 'subject_mastery' then
    select count(*), count(*) filter (where a.is_correct)
      into v_answered, v_correct
      from public.attempts as a
      join public.exercises as e on e.id = a.exercise_id
     where a.child_id = p_child_id
       and e.subject_code = p_rule ->> 'subject_code'
       and a.outcome = 'answered';

    -- Le plancher de réponses n'est pas une coquetterie : 100 % sur deux
    -- questions ne dit rien, et décerner un badge de maîtrise là-dessus
    -- décrédibiliserait tous les autres.
    if v_answered < (p_rule ->> 'min_answers')::integer then
      return false;
    end if;

    return (v_correct * 100) >= (p_rule ->> 'threshold_pct')::integer * v_answered;
  end if;

  -- Type inconnu : on ne devine pas. Le schéma JSON aurait dû le refuser.
  return false;
end;
$fn$;

comment on function public.badge_rule_is_met is
  'Évalue une règle de badge pour un enfant. Un type inconnu rend faux : on ne devine pas une condition.';

-- --------------------------------------------------- attribution
-- Appelée par un trigger après chaque tentative. Pourquoi un trigger et non un
-- appel depuis l'application : iOS et Android écriront les mêmes tentatives, et
-- une attribution côté client serait appliquée sur un client sur trois.
create or replace function public.award_badges(p_child_id uuid)
returns integer
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_parent_id uuid;
  v_awarded integer := 0;
begin
  select parent_id into v_parent_id from public.children where id = p_child_id;
  if v_parent_id is null then
    return 0;
  end if;

  insert into public.student_badges (child_id, badge_code, awarded_at)
  select p_child_id, b.code, public.app_now(v_parent_id)
    from public.badges as b
   where b.status = 'published'
     and b.rule is not null
     and not exists (
       select 1 from public.student_badges as sb
        where sb.child_id = p_child_id and sb.badge_code = b.code
     )
     and public.badge_rule_is_met(p_child_id, b.rule)
  on conflict do nothing;

  get diagnostics v_awarded = row_count;
  return v_awarded;
end;
$fn$;

comment on function public.award_badges is
  'Attribue les badges nouvellement mérités. Jamais appelée par un client : un trigger s''en charge après chaque tentative.';

create or replace function public.award_badges_after_attempt()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  perform public.award_badges(new.child_id);
  return null;
end;
$fn$;

-- AFTER, et par ligne : l'attribution ne doit jamais empêcher l'enregistrement
-- d'une réponse. Un badge manqué se rattrape à la tentative suivante ; une
-- réponse perdue, non.
create trigger attempts_award_badges
  after insert on public.attempts
  for each row execute function public.award_badges_after_attempt();

-- ------------------------------------------------------------ privilèges
revoke execute on function public.badge_rule_is_met(uuid, jsonb) from public, anon, authenticated;
revoke execute on function public.award_badges(uuid) from public, anon, authenticated;
revoke execute on function public.award_badges_after_attempt() from public, anon, authenticated;

-- --------------------------------------------------------- badges semés
-- EN MIGRATION et non dans le seed : le seed ne part pas en production (il
-- contient des comptes de démonstration), et une base distante sans badge
-- rendrait la fonction invisible. Même raisonnement qu'en phase 1 pour les
-- textes d'interface et les référentiels.
--
-- Les conditions sont volontairement atteignables : un badge qu'on ne décroche
-- jamais ne motive personne. Aïda les modifiera depuis l'administration, sans
-- migration — c'est tout l'intérêt d'une règle écrite en données.
--
-- `on conflict do nothing` : un rejeu de migration n'écrase pas une correction
-- faite depuis l'administration.
insert into public.badges (code, label, description, icon_name, status, sort_order, rule) values
  ('premier-exercice',
   '{"fr":"Premier pas","en":"First step"}',
   '{"fr":"Ta première bonne réponse.","en":"Your first correct answer."}',
   'sprout', 'published', 10,
   '{"type":"correct_answers","count":1}'),

  ('dix-bonnes-reponses',
   '{"fr":"Dix sur dix","en":"Ten of them"}',
   '{"fr":"Dix bonnes réponses, toutes matières confondues.","en":"Ten correct answers, any subject."}',
   'target', 'published', 20,
   '{"type":"correct_answers","count":10}'),

  ('dix-sans-aide',
   '{"fr":"Sans filet","en":"No safety net"}',
   '{"fr":"Dix bonnes réponses trouvées sans indice.","en":"Ten correct answers found without a hint."}',
   'compass', 'published', 30,
   '{"type":"correct_answers","count":10,"without_hints":true}'),

  ('trois-jours',
   '{"fr":"Trois jours de suite","en":"Three days in a row"}',
   '{"fr":"Trois jours d''affilée avec au moins une réponse.","en":"Three days in a row with at least one answer."}',
   'flame', 'published', 40,
   '{"type":"streak_days","count":3}'),

  ('francais-solide',
   '{"fr":"Français solide","en":"Solid French"}',
   '{"fr":"Huit bonnes réponses sur dix en français, sur au moins dix questions.","en":"Eight correct out of ten in French, over at least ten questions."}',
   'book', 'published', 50,
   '{"type":"subject_mastery","subject_code":"francais","threshold_pct":80,"min_answers":10}')
on conflict (code) do nothing;
