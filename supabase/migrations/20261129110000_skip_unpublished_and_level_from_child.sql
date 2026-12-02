-- ============================================================================
-- DEUX RÈGLES DE PRODUIT QUITTENT TYPESCRIPT POUR LA BASE.
--
-- Relevé de la phase I0 (`docs/ios/logique-a-deplacer.md`, sections S4 et S5),
-- lot 2 du brief `docs/brief-sql-avant-swift.md` (« B + C »). `CLAUDE.md` est
-- net : une règle écrite côté web ne s'applique qu'à un client sur trois. Les
-- deux règles ci-dessous étaient écrites dans deux actions serveur Next.js ;
-- iOS devrait les réécrire en Swift pour se comporter comme le web.
--
-- B — LA QUESTION RETIRÉE PENDANT LA SÉRIE (S5).
--   Aujourd'hui `answerAction` appelle `record_attempt`, et SUR L'ERREUR OL012
--   rappelle la fonction avec `p_outcome = 'skipped'` pour que la série
--   continue. La règle — « si Aïda dépublie un exercice pendant qu'un enfant
--   est dessus, la question est sautée et la série continue » — vit donc dans
--   un fichier TypeScript, reconnaissance du code d'erreur comprise. Si iOS
--   l'oublie, un enfant perd sa série entière : exactement le défaut bloquant
--   n° 1 de la recette du 11 novembre 2026.
--
--   `record_attempt` gagne `p_skip_if_unpublished boolean default false`. À
--   `true`, un exercice dépublié n'est plus une erreur : la fonction écrit
--   elle-même la tentative `skipped`, en UNE transaction, et son retour le dit.
--
-- C — LE NIVEAU D'UNE SÉRIE VIENT DE L'ENFANT (S4).
--   Aujourd'hui `startSessionAction` lit `children.level_code` pour le repasser
--   en `p_level_code`. La base le sait déjà (elle reçoit `p_child_id`), et le
--   client PEUT MENTIR : un `p_level_code` forgé ouvrait une série d'un autre
--   niveau, parce que la fonction vérifiait la filiation de l'enfant, pas
--   l'accord entre l'enfant et le niveau annoncé. Et le niveau de la série
--   choisit les exercices posés (`app/enfant/serie/[id]/page.tsx`).
--
--   `p_level_code` à `null` → la fonction lit `public.children.level_code`.
--   Un `p_level_code` fourni et DIFFÉRENT → refus explicite, nouveau code
--   OL069.
--
-- Décision et justifications : `docs/adr/0058-le-saut-et-le-niveau-passent-en-base.md`.
-- Les deux fonctions sont déjà SECURITY DEFINER : elles gardent leur
-- `set search_path = ''` et leurs noms qualifiés.
-- ============================================================================

-- ======================================================= B. record_attempt
-- POURQUOI UN ARGUMENT, ET NON UN CHANGEMENT DE COMPORTEMENT.
-- `record_attempt` est appelée ailleurs : les tests pgTAP de la phase 2 (92,
-- 93, 96, B6) vérifient qu'un exercice dépublié est REFUSÉ. Faire du saut le
-- comportement par défaut ferait passer un saut pour un succès dans un test
-- qui éprouvait un refus — le test resterait vert en ayant cessé de vérifier
-- quoi que ce soit. Le défaut reste donc `false`, et seuls les écrans de série
-- (web, iOS, Android) passent `true`.
--
-- LE NOMBRE D'ARGUMENTS CHANGE, donc la signature change : CREATE OR REPLACE
-- créerait une SECONDE fonction, et un appel à sept arguments deviendrait
-- ambigu entre les deux. D'où le DROP, puis les privilèges reposés sur la
-- nouvelle signature — c'est le motif de `20261111140000` et de
-- `20261106140200`.
drop function public.record_attempt(uuid, uuid, text, integer, integer, integer, public.attempt_outcome);

create function public.record_attempt(
  p_session_id uuid,
  p_exercise_id uuid,
  p_choice_id text default null,
  p_item_index integer default 0,
  p_hints_used integer default 0,
  p_client_elapsed_ms integer default null,
  p_outcome public.attempt_outcome default 'answered',
  -- Le drapeau de l'écran de série : « si cette question vient d'être retirée,
  -- saute-la et dis-le-moi, au lieu de me renvoyer un refus que je devrais
  -- reconnaître et rattraper moi-même ».
  p_skip_if_unpublished boolean default false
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
  -- Ce qui sera réellement écrit. Il ne vaut pas toujours `p_outcome` : une
  -- réponse sur un exercice dépublié devient un saut quand l'appelant l'a
  -- demandé.
  v_outcome public.attempt_outcome := p_outcome;
  -- `true` seulement quand la fonction a changé le geste d'elle-même. Le
  -- retour le dit, pour qu'un client sache distinguer « l'enfant a passé la
  -- question » de « la question a disparu sous ses yeux » et choisisse son
  -- message.
  v_auto_skipped boolean := false;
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

  -- L'exercice n'a JAMAIS existé : aucun geste n'a de sens dessus, et le
  -- drapeau n'ouvre pas la porte à un identifiant inventé.
  if v_correct_choice is null then
    raise exception 'Exercice introuvable ou non publié.'
      using errcode = 'OL012';
  end if;

  -- IL EXISTE MAIS N'EST PLUS PUBLIÉ. On refuse toujours de le NOTER — on ne
  -- note personne sur une question retirée. Mais si l'appelant a dit qu'il
  -- était au milieu d'une série, on SAUTE ici, dans la même transaction, au
  -- lieu de lui renvoyer OL012 pour qu'il rappelle la fonction.
  if p_outcome = 'answered' and not v_exercise_published then
    if p_skip_if_unpublished then
      v_outcome := 'skipped';
      v_auto_skipped := true;
      -- Un saut ne porte aucune réponse : le choix coché ne veut plus rien
      -- dire sur une question qui ne sera pas notée.
      v_choice_id := null;
    else
      raise exception 'Exercice introuvable ou non publié.'
        using errcode = 'OL012';
    end if;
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

  -- Le plafond ne compte QUE les réponses, et il ne s'applique donc pas à un
  -- saut : sauter une question déjà essayée deux fois doit rester possible,
  -- sinon on retombe dans l'impasse qu'on corrige.
  if v_outcome = 'answered' and v_answered + 1 > v_max_tries then
    raise exception 'Nombre d''essais dépassé pour cette question (% autorisés).', v_max_tries
      using errcode = 'OL013';
  end if;

  -- Deux plages de numéros qui ne se touchent pas (audit de la PR 26, point 4) :
  -- une réponse prend son rang parmi les réponses, un saut prend un numéro
  -- au-dessus du plafond et au-dessus de tout ce qui existe.
  v_attempt_no := case
                    when v_outcome = 'answered' then v_answered + 1
                    else greatest(v_highest, v_max_tries) + 1
                  end;

  select coalesce(max(a.answered_at), (select s.started_at from public.attempt_sessions as s where s.id = p_session_id))
    into v_started_at
    from public.attempts as a
   where a.session_id = p_session_id;

  v_is_correct := (v_outcome = 'answered' and v_choice_id is not null and v_choice_id = v_correct_choice);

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
    case when v_outcome = 'answered' then v_now else null end,
    p_client_elapsed_ms,
    v_outcome
  );

  return jsonb_build_object(
    'is_correct', v_is_correct,
    'attempt_no', v_attempt_no,
    -- Ce qui reste se compte en RÉPONSES, pas en lignes.
    'tries_left', case
                    when v_outcome = 'answered' then greatest(v_max_tries - (v_answered + 1), 0)
                    else 0
                  end,
    'hints_used', greatest(coalesce(p_hints_used, 0), 0),
    -- C'est CETTE clé que l'écran lit, et non l'absence d'erreur : elle dit
    -- `skipped` quand la question a été écartée, quelle qu'en soit la raison.
    'outcome', v_outcome,
    -- Et celle-ci dit POURQUOI, quand la base a tranché seule.
    'auto_skipped', v_auto_skipped
  );
end;
$fn$;

comment on function public.record_attempt is
  'Enregistre une tentative. Une réponse exige un exercice publié ; une question SAUTÉE est acceptée même sur un exercice dépublié. Avec p_skip_if_unpublished, un exercice dépublié n''est plus un refus : la fonction écrit elle-même le saut et le dit dans outcome (auto_skipped à true), pour qu''une série ne se bloque jamais et qu''aucun client n''ait à rattraper OL012. Un saut ne consomme aucun essai, ne décale aucun numéro de réponse et n''entre dans aucun chiffre.';

revoke execute on function public.record_attempt(uuid, uuid, text, integer, integer, integer, public.attempt_outcome, boolean) from public, anon, authenticated;
grant execute on function public.record_attempt(uuid, uuid, text, integer, integer, integer, public.attempt_outcome, boolean) to authenticated;

-- ================================================= C. start_attempt_session
-- La signature ne change pas — `p_level_code` était DÉJÀ `default null`, et
-- personne ne s'en servait. C'est le corps qui change, donc CREATE OR REPLACE
-- suffit et les privilèges posés en `20261106170200` restent valables.
--
-- POURQUOI UN DÉSACCORD EST REFUSÉ, ET NON CORRIGÉ EN SILENCE. Remplacer sans
-- rien dire ferait marcher un client qui se trompe, et le laisserait croire
-- qu'il a ouvert la série qu'il demandait. Le bon moment pour apprendre qu'on
-- envoie un niveau qui n'est pas celui de l'enfant est le premier appel, pas
-- le jour où un parent se demande pourquoi son CE2 lit du CM2.
create or replace function public.start_attempt_session(
  p_child_id uuid,
  p_kind public.attempt_session_kind,
  p_subject_code text default null,
  p_level_code text default null,
  p_text_id uuid default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_parent_id uuid;
  v_child_level text;
  v_session_id uuid;
  -- La chaîne vide n'est pas un niveau : elle vaut « tu décides ». Sans cela,
  -- un formulaire qui envoie un champ vide se verrait refuser sa série.
  v_asked text := nullif(btrim(coalesce(p_level_code, '')), '');
begin
  select parent_id, level_code
    into v_parent_id, v_child_level
    from public.children
   where id = p_child_id;

  if v_parent_id is null or v_parent_id is distinct from auth.uid() then
    raise exception 'Profil enfant inconnu ou hors de ce compte.'
      using errcode = 'OL010';
  end if;

  if not public.has_active_access(v_parent_id) then
    raise exception 'Abonnement nécessaire pour commencer une série.'
      using errcode = 'OL020';
  end if;

  if v_asked is not null and v_asked is distinct from v_child_level then
    raise exception 'Le niveau demandé (%) n''est pas celui de cet enfant (%).', v_asked, v_child_level
      using errcode = 'OL069';
  end if;

  insert into public.attempt_sessions (child_id, kind, subject_code, level_code, text_id, started_at)
  -- `v_child_level` et non `p_level_code` : quand le niveau est fourni il est
  -- égal à celui de l'enfant (la garde ci-dessus l'a vérifié), et quand il est
  -- absent c'est celui de l'enfant qu'il faut écrire.
  values (p_child_id, p_kind, p_subject_code, v_child_level, p_text_id, public.app_now(v_parent_id))
  returning id into v_session_id;

  return v_session_id;
end;
$fn$;

comment on function public.start_attempt_session is
  'Ouvre une série de tentatives pour un enfant du compte appelant. Le niveau vient de children.level_code : p_level_code est facultatif, et un niveau différent de celui de l''enfant est refusé (OL069) plutôt que remplacé en silence. Date posée sur l''heure applicative.';

-- ===================================================== le texte du refus
-- Pas de code sans phrase : un refus muet retomberait sur « L'opération n'a pas
-- abouti. Réessayez. », qui invite à refaire ce qui vient d'échouer.
--
-- Le texte parle au parent, parce que c'est lui qui peut agir : le niveau se
-- change dans le profil de l'enfant. Il ne nomme ni code, ni fonction.
insert into public.ui_strings (key, lang, value, context) values
  ('error.OL069', 'fr',
   'Le niveau demandé n''est pas celui de cet enfant. Changez-le dans son profil, ou laissez l''application le choisir.',
   'Refus de la base'),
  ('error.OL069', 'en',
   'The level asked for is not this child''s level. Change it in the child''s profile, or let the app choose it.',
   'Database refusal');
