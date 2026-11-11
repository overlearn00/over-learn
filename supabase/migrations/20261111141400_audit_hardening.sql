-- LES CINQ POINTS DE L'AUDIT DE LA PR 26.
--
-- Quatre d'entre eux ont la même forme, et c'est elle qu'il faut retenir : une
-- règle écrite dans Next.js n'existe que pour le chemin qui passe par cet
-- écran. L'import, la restauration d'une révision et l'API REST l'ignorent.
-- Tout ce qui est repris ici redescend donc dans Postgres, où les trois
-- clients à venir la trouveront.

-- ====================================== 1. une formule, c'est l'administration
-- Un éditeur écrit le contenu ; il ne touche pas aux tarifs. `content_delete_check`
-- vérifiait `admin OU editor` pour TOUT, formules comprises : un éditeur
-- pouvait donc supprimer une formule tarifaire qui n'avait pas encore de prix
-- Stripe — c'est-à-dire celle qu'on est en train de préparer.
--
-- La garde du rôle vit ICI et non dans l'écran, parce que `delete_content`
-- s'appuie sur cette fonction et en hérite.

-- ============== 2. le TYPE d'un exercice déjà répondu ne change plus, nulle part
-- Le contrôle était dans `lib/admin.ts` : l'écran ne PROPOSAIT pas le champ.
-- Mais l'import « mettre à jour l'existant » écrit `type` sans rien demander,
-- et `restore_content_revision` le remet tel qu'il était dans la photo. Les
-- deux pouvaient donc transformer une `reformulation` à laquelle des enfants
-- ont répondu en `comprehension` — et toutes les tentatives enregistrées
-- devenaient incomparables, en silence.
--
-- Un DÉCLENCHEUR refuse le changement, quel que soit le chemin.

-- ---------------------------------------------- l'exercice est-il vierge ?
-- Même question que `exercise_is_untouched`, SANS le contrôle du rôle : un
-- déclencheur juge la LIGNE, pas l'appelant. `exercise_is_untouched` s'appuie
-- dessus et ajoute le rôle, pour que les deux ne puissent pas diverger.
create or replace function public.exercise_is_blank(p_exercise_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select exists (
           select 1 from public.exercises as e
            where e.id = p_exercise_id and e.status = 'draft'
         )
     and not public.content_was_published('exercise', p_exercise_id::text)
     and not exists (
           select 1 from public.attempts as a where a.exercise_id = p_exercise_id
         )
$fn$;

comment on function public.exercise_is_blank is
  'Vrai si cet exercice est un brouillon jamais publié et jamais tenté. Juge la ligne, pas l''appelant : c''est ce dont un déclencheur a besoin.';

revoke execute on function public.exercise_is_blank(uuid) from public, anon, authenticated;

-- `exercise_is_untouched` ne garde que ce qu'elle apporte : le contrôle du
-- rôle. La règle, elle, n'est écrite qu'une fois — deux copies finiraient par
-- répondre deux choses, et l'écran proposerait un champ que le déclencheur
-- refuse.
create or replace function public.exercise_is_untouched(p_exercise_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select public.is_staff(array['admin', 'editor']::public.staff_role[])
     and public.exercise_is_blank(p_exercise_id)
$fn$;

comment on function public.exercise_is_untouched is
  'Vrai si cet exercice est un brouillon jamais publié et jamais tenté, ET si l''appelant est de l''équipe éditoriale. Sert à l''écran ; le déclencheur, lui, appelle exercise_is_blank.';

revoke execute on function public.exercise_is_untouched(uuid) from public, anon;
grant execute on function public.exercise_is_untouched(uuid) to authenticated;

create or replace function public.exercises_type_is_frozen()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if not public.exercise_is_blank(old.id) then
    raise exception 'Le type d''un exercice déjà publié ou déjà tenté ne peut plus changer.'
      using errcode = 'OL066';
  end if;

  return new;
end;
$fn$;

comment on function public.exercises_type_is_frozen is
  'Refuse un changement de type sur un exercice qui a servi. Tient pour le formulaire, pour l''import et pour la restauration d''une révision.';

revoke execute on function public.exercises_type_is_frozen() from public, anon, authenticated;

create trigger exercises_type_frozen
  before update of type on public.exercises
  for each row when (old.type is distinct from new.type)
  execute function public.exercises_type_is_frozen();

-- ================= 3. « jamais publié » ne peut pas reposer sur le seul journal
-- Le journal d'audit date de la phase 3c. Tout ce qui existait AVANT lui — le
-- contenu de démonstration, inséré directement en `published` — n'y a aucune
-- ligne : il passait donc pour « jamais publié ».
--
-- Pire, le cas le plus courant échappait au test : dépublier écrit
-- `{from: published, to: draft}`, et on ne cherchait que `to = 'published'`.
-- Un exercice publié une semaine puis remis en brouillon devenait supprimable.
--
-- Deux traces supplémentaires, indépendantes :
--   * la transition QUITTÉE (`from`), et non seulement celle atteinte ;
--   * les photos de `content_revisions`, antérieures au journal : une ligne
--     modifiée alors qu'elle était publiée en garde une avec `status`
--     « published ».
create or replace function public.content_was_published(p_entity text, p_id text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select exists (
           select 1
             from public.admin_audit_log as a
            where a.action = 'status_changed'
              and a.entity_type = p_entity
              and a.entity_id = p_id
              and (a.details ->> 'to' = 'published' or a.details ->> 'from' = 'published')
         )
      or exists (
           select 1
             from public.content_revisions as r
            where r.entity_type = p_entity
              and r.entity_id::text = p_id
              and r.snapshot ->> 'status' = 'published'
         )
$fn$;

comment on function public.content_was_published is
  'Vrai si une trace dit que cet élément a été publié un jour : le journal (statut atteint OU quitté) ou une photo de révision. Le statut actuel ne dit rien du passé.';

revoke execute on function public.content_was_published(text, text) from public, anon, authenticated;

-- ------------------- le motif qui empêche de supprimer, élargi
create or replace function public.content_delete_check(p_entity text, p_id uuid)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_status public.content_status;
  v_attempts integer := 0;
  v_price text;
begin
  -- UNE FORMULE EST UNE AFFAIRE D'ADMINISTRATION. Un éditeur écrit le
  -- contenu ; il ne supprime pas un tarif, même sans prix Stripe.
  if p_entity = 'plan' then
    if not public.is_staff(array['admin']::public.staff_role[]) then
      raise exception 'Réservé à l''administration.' using errcode = 'OL033';
    end if;

    select stripe_price_id into v_price from public.plans where id = p_id;
    if not found then
      return 'élément introuvable';
    end if;
    if v_price is not null then
      return 'un tarif Stripe y est rattaché';
    end if;
    return null;
  end if;

  if not public.is_staff(array['admin', 'editor']::public.staff_role[]) then
    raise exception 'Réservé à l''équipe éditoriale.' using errcode = 'OL033';
  end if;

  if p_entity = 'exercise' then
    select status into v_status from public.exercises where id = p_id;
    select count(*)::integer into v_attempts
      from public.attempts where exercise_id = p_id;
  elsif p_entity = 'text' then
    select status into v_status from public.texts where id = p_id;
  elsif p_entity = 'lesson' then
    select status into v_status from public.lessons where id = p_id;
  elsif p_entity = 'faq_item' then
    select status into v_status from public.faq_items where id = p_id;
  else
    raise exception 'Type d''élément inconnu : %.', p_entity using errcode = 'OL035';
  end if;

  if v_status is null then
    return 'élément introuvable';
  end if;

  if v_status <> 'draft' then
    return 'il n''est pas en brouillon';
  end if;

  if public.content_was_published(p_entity, p_id::text) then
    return 'il a déjà été publié';
  end if;

  if v_attempts > 0 then
    return 'des élèves y ont déjà répondu';
  end if;

  /*
    LE TRAVAIL DES ENFANTS EST UNE TRACE À PART ENTIÈRE.

    Un statut et un journal disent ce que l'ÉQUIPE a fait. Ils ne disent pas
    qu'un enfant a lu ce texte hier. Une ressource avec de l'avancement de
    lecture n'est pas vierge : la supprimer effacerait cet avancement par
    cascade, et la page « Reprendre une ressource » d'un enfant perdrait sa
    place sans explication.
  */
  if p_entity in ('text', 'lesson') then
    if exists (
      select 1 from public.reading_progress as rp
       where rp.resource_type = p_entity and rp.resource_id = p_id
    ) then
      return 'un enfant l''a déjà lu';
    end if;
  end if;

  -- Un texte porte des questions. Si des enfants y ont répondu, supprimer le
  -- texte les laisserait sans leur passage.
  if p_entity = 'text' then
    if exists (
      select 1
        from public.attempts as a
        join public.exercises as e on e.id = a.exercise_id
       where e.text_id = p_id
    ) then
      return 'des élèves ont répondu à une question qui s''y rattache';
    end if;
  end if;

  return null;
end;
$fn$;

comment on function public.content_delete_check is
  'Le motif qui empêche de supprimer un élément, ou NULL. Regarde le statut, le passé de publication, les tentatives et le travail de lecture des enfants. Une formule est réservée à l''administration.';

revoke execute on function public.content_delete_check(text, uuid) from public, anon;
grant execute on function public.content_delete_check(text, uuid) to authenticated;

-- ============== 4. une question SAUTÉE ne consomme pas un essai, et elle clôt
-- `attempt_no` comptait TOUTES les lignes, saut compris. Trois conséquences :
--   * sauter une question consommait un essai, donc la suivante pouvait être
--     refusée (OL013) sur une question jamais répondue ;
--   * `child_metrics` lit `attempt_no = 1` pour « trouvée du premier coup » :
--     une réponse juste après un saut passait pour un second essai ;
--   * `settled_exercise_answer` comptait le saut comme un essai consommé et
--     révélait donc la bonne réponse plus tôt que prévu.
--
-- LA DIFFICULTÉ EST DANS LA CLÉ. `(session, exercice, item, essai)` est UNIQUE.
-- Numéroter les réponses par leur rang parmi les réponses, et les sauts par
-- leur rang parmi toutes les lignes, laisserait deux lignes se disputer le
-- numéro 1 dès qu'un saut vient en premier.
--
-- Les deux familles de numéros vivent donc dans des plages SÉPARÉES : une
-- réponse ne dépasse jamais le plafond d'essais (la garde le refuse), et un
-- saut prend un numéro au-dessus de ce plafond ET au-dessus de tout ce qui
-- existe déjà. Les deux ne peuvent plus se rencontrer.
create or replace function public.record_attempt(
  p_session_id uuid,
  p_exercise_id uuid,
  p_choice_id text default null,
  p_item_index integer default 0,
  p_hints_used integer default 0,
  p_client_elapsed_ms integer default null,
  p_outcome public.attempt_outcome default 'answered'
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_child_id uuid;
  v_parent_id uuid;
  v_ended_at timestamptz;
  v_max_tries integer;
  v_answered integer;
  v_highest integer;
  v_attempt_no integer;
  v_correct_choice text;
  v_exercise_published boolean;
  v_is_correct boolean;
  v_now timestamptz;
  v_started_at timestamptz;
  v_choice_id text := nullif(btrim(coalesce(p_choice_id, '')), '');
begin
  select s.child_id, c.parent_id, s.ended_at
    into v_child_id, v_parent_id, v_ended_at
    from public.attempt_sessions as s
    join public.children as c on c.id = s.child_id
   where s.id = p_session_id;

  if v_parent_id is null or v_parent_id is distinct from auth.uid() then
    raise exception 'Série de tentatives inconnue ou hors de ce compte.'
      using errcode = 'OL010';
  end if;

  if not public.has_active_access(v_parent_id) then
    raise exception 'Abonnement nécessaire pour continuer les exercices.'
      using errcode = 'OL020';
  end if;

  if v_ended_at is not null then
    raise exception 'Cette série est terminée, elle n''accepte plus de réponse.'
      using errcode = 'OL011';
  end if;

  select e.correct_choice_id,
         (e.status = 'published' and (e.publish_at is null or e.publish_at <= now()))
    into v_correct_choice, v_exercise_published
    from public.exercises as e
   where e.id = p_exercise_id;

  if v_correct_choice is null then
    raise exception 'Exercice introuvable ou non publié.'
      using errcode = 'OL012';
  end if;

  -- Il existe mais n'est plus publié : on refuse de le NOTER, on accepte de le
  -- SAUTER. C'est la correction du n° 1 de la recette.
  if p_outcome = 'answered' and not v_exercise_published then
    raise exception 'Exercice introuvable ou non publié.'
      using errcode = 'OL012';
  end if;

  v_now := public.app_now(v_parent_id);
  v_max_tries := public.app_setting_int('attempts_max_tries_per_item', 2);

  select count(*) filter (where a.outcome = 'answered')::integer,
         coalesce(max(a.attempt_no), 0)::integer
    into v_answered, v_highest
    from public.attempts as a
   where a.session_id = p_session_id
     and a.exercise_id = p_exercise_id
     and a.item_index = p_item_index;

  -- Le plafond ne compte QUE les réponses. Sauter n'a jamais été un essai.
  if p_outcome = 'answered' and v_answered + 1 > v_max_tries then
    raise exception 'Nombre d''essais dépassé pour cette question (% autorisés).', v_max_tries
      using errcode = 'OL013';
  end if;

  -- Le numéro d'une RÉPONSE est son rang parmi les réponses : c'est lui que
  -- `child_metrics` lit pour « trouvée du premier coup », et un saut ne doit
  -- donc plus le décaler. Un saut prend un numéro au-dessus du plafond et
  -- au-dessus de tout ce qui existe : les deux plages ne se touchent pas.
  v_attempt_no := case
                    when p_outcome = 'answered' then v_answered + 1
                    else greatest(v_highest, v_max_tries) + 1
                  end;

  select coalesce(max(a.answered_at), (select s.started_at from public.attempt_sessions as s where s.id = p_session_id))
    into v_started_at
    from public.attempts as a
   where a.session_id = p_session_id;

  v_is_correct := (p_outcome = 'answered' and v_choice_id is not null and v_choice_id = v_correct_choice);

  insert into public.attempts (
    session_id, child_id, exercise_id, item_index, attempt_no,
    answer, is_correct, hints_used, started_at, answered_at,
    client_elapsed_ms, outcome
  ) values (
    p_session_id, v_child_id, p_exercise_id, p_item_index, v_attempt_no,
    case when v_choice_id is null then null else jsonb_build_object('choice_id', v_choice_id) end,
    v_is_correct,
    greatest(coalesce(p_hints_used, 0), 0),
    v_started_at,
    case when p_outcome = 'answered' then v_now else null end,
    p_client_elapsed_ms,
    p_outcome
  );

  return jsonb_build_object(
    'is_correct', v_is_correct,
    'attempt_no', v_attempt_no,
    -- Ce qui reste se compte en RÉPONSES, pas en lignes.
    'tries_left', case
                    when p_outcome = 'answered' then greatest(v_max_tries - (v_answered + 1), 0)
                    else 0
                  end,
    'hints_used', greatest(coalesce(p_hints_used, 0), 0),
    'outcome', p_outcome
  );
end;
$fn$;

comment on function public.record_attempt is
  'Enregistre une tentative. Une réponse exige un exercice publié ; une question SAUTÉE est acceptée même sur un exercice dépublié. Un saut ne consomme aucun essai, ne décale aucun numéro de réponse et n''entre dans aucun chiffre.';

-- La bonne réponse ne se révèle qu'une fois les RÉPONSES épuisées : un saut
-- n'est pas un essai consommé, et une question sautée ne la révèle jamais.
create or replace function public.settled_exercise_answer(
  p_session_id uuid,
  p_exercise_id uuid,
  p_item_index integer default 0
)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_parent_id uuid;
  v_max_tries integer;
  v_tries integer;
  v_correct boolean;
begin
  select c.parent_id
    into v_parent_id
    from public.attempt_sessions as s
    join public.children as c on c.id = s.child_id
   where s.id = p_session_id;

  if v_parent_id is null or v_parent_id is distinct from auth.uid() then
    raise exception 'Série de tentatives inconnue ou hors de ce compte.'
      using errcode = 'OL010';
  end if;

  select count(*) filter (where a.outcome = 'answered')::integer,
         coalesce(bool_or(a.is_correct), false)
    into v_tries, v_correct
    from public.attempts as a
   where a.session_id = p_session_id
     and a.exercise_id = p_exercise_id
     and a.item_index = p_item_index;

  v_max_tries := public.app_setting_int('attempts_max_tries_per_item', 2);

  -- Question encore ouverte : on ne rend RIEN. C'est la même règle que l'écran
  -- applique à l'explication, et c'est elle qui protège le second essai.
  if not v_correct and v_tries < v_max_tries then
    return null;
  end if;

  return (select e.correct_choice_id from public.exercises as e where e.id = p_exercise_id);
end;
$fn$;

comment on function public.settled_exercise_answer is
  'Identifiant du bon choix d''une question RÉGLÉE dans cette série (réussie ou RÉPONSES épuisées). Rend NULL tant qu''une réponse reste possible, et sur une question seulement sautée.';

revoke execute on function public.settled_exercise_answer(uuid, uuid, integer)
  from public, anon, authenticated;
grant execute on function public.settled_exercise_answer(uuid, uuid, integer) to authenticated;

-- ========== 5. l'aperçu dit AVANT l'écriture ce qui partira en ligne
-- « Mettre à jour l'existant » touche aussi ce qui est PUBLIÉ, et c'est voulu :
-- corriger une faute de frappe dans un texte en ligne est le cas d'usage.
-- Mais l'aperçu ne le disait pas. On lisait « 12 lignes prêtes », on cliquait,
-- et douze contenus que des enfants ont sous les yeux changeaient — sans que
-- rien n'ait annoncé que c'était en ligne, et non en brouillon.
--
-- Le compte est rendu par l'aperçu, pas calculé par l'écran : c'est la base qui
-- sait quel statut porte chaque clé.
create or replace function public.validate_content_import(
  p_kind text,
  p_rows jsonb,
  p_update_existing boolean default false
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_row jsonb;
  v_errors text[];
  v_report jsonb := '[]'::jsonb;
  v_line integer := 0;
  v_valid integer := 0;
  v_seen text[] := array[]::text[];
  v_key text;
  v_status public.content_status;
  v_published integer := 0;
begin
  if not public.is_staff(array['admin', 'editor']::public.staff_role[]) then
    raise exception 'Réservé à l''équipe éditoriale.' using errcode = 'OL033';
  end if;

  if public.content_import_columns(p_kind) is null then
    raise exception 'Type d''import inconnu : %.', p_kind using errcode = 'OL035';
  end if;

  if jsonb_typeof(p_rows) <> 'array' then
    raise exception 'Le tableau de lignes est attendu.' using errcode = 'OL050';
  end if;

  -- Le plafond s'applique DÈS LA VALIDATION : un rapport de dix mille lignes
  -- coûte déjà la mémoire qu'on voulait épargner.
  if jsonb_array_length(p_rows) > public.app_setting_int('content_import_max_rows', 2000) then
    raise exception 'Fichier trop long : % lignes pour un maximum de %.',
      jsonb_array_length(p_rows),
      public.app_setting_int('content_import_max_rows', 2000)
      using errcode = 'OL051';
  end if;

  for v_row in select value from jsonb_array_elements(p_rows) loop
    -- La ligne 1 du fichier est l'en-tête : la première ligne de données est
    -- la 2. Le rapport doit désigner la ligne que la personne voit dans son
    -- tableur, pas un index de tableau.
    v_line := v_line + 1;
    v_errors := public.content_import_row_errors(p_kind, v_row, v_seen, p_update_existing);
    v_key := public.content_import_key(p_kind, v_row);

    -- COMBIEN DE CONTENUS EN LIGNE SERONT TOUCHÉS. Compté à la PREMIÈRE
    -- occurrence de la clé seulement : une leçon occupe plusieurs lignes, et
    -- elle n'est qu'un seul contenu.
    if p_update_existing and v_key is not null and not (v_key = any (v_seen)) then
      v_status := null;

      if p_kind = 'text' then
        select t.status into v_status from public.texts as t where t.slug = v_key;
      elsif p_kind = 'lesson' then
        select l.status into v_status from public.lessons as l where l.slug = v_key;
      else
        select e.status into v_status from public.exercises as e where e.code = v_key;
      end if;

      if v_status = 'published' then
        v_published := v_published + 1;
      end if;
    end if;

    if v_key is not null then
      v_seen := v_seen || v_key;
    end if;

    if array_length(v_errors, 1) is null then
      v_valid := v_valid + 1;
    end if;

    v_report := v_report || jsonb_build_object(
      'line', v_line + 1,
      'ok', array_length(v_errors, 1) is null,
      'errors', to_jsonb(v_errors)
    );
  end loop;

  return jsonb_build_object(
    'kind', p_kind,
    'total', v_line,
    'valid', v_valid,
    'rejected', v_line - v_valid,
    'published_updates', v_published,
    'rows', v_report
  );
end;
$fn$;

comment on function public.validate_content_import is
  'Contrôle un tableau d''import sans rien écrire, ligne par ligne. Dit aussi combien de contenus DÉJÀ PUBLIÉS seraient modifiés : une mise à jour part en ligne tout de suite.';

revoke execute on function public.validate_content_import(text, jsonb, boolean) from public, anon;
grant execute on function public.validate_content_import(text, jsonb, boolean) to authenticated;
