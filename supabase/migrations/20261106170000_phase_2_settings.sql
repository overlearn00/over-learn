-- Réglages de la phase 2 : ce que mesure une tentative, et comment se lit un
-- test de positionnement.
--
-- Pourquoi en base et pas dans le code : ce sont des choix PÉDAGOGIQUES, pas
-- des règles de sécurité. Deux essais par question plutôt qu'un, un indice qui
-- compte ou non, un chrono montré ou caché : tout cela se discute avec un
-- enseignant et bougera. Écrit dans une constante SQL ou dans du TypeScript,
-- chaque changement d'avis coûterait une migration et un déploiement. Écrit
-- ici, c'est un UPDATE que l'administration fera elle-même.
--
-- Ce n'est toujours pas un fourre-tout : la validation liste les clés une par
-- une, avec leurs bornes. Une clé inconnue reste refusée, pour que personne ne
-- fasse passer une règle métier sans l'écrire quelque part.
--
-- Les réglages des notifications et de l'abonnement n'arrivent PAS ici : ils
-- viendront avec les écrans qui les utilisent. Un réglage livré sans son écran
-- fige une hypothèse que personne ne peut encore contredire.

-- -------------------------------------------------- lecture typée
-- `app_setting_int` existe déjà. Les deux suivantes suivent le même contrat :
-- SECURITY DEFINER, `search_path` vide, aucun privilège client, et un repli si
-- la ligne a été supprimée — l'application ne doit jamais rester sans réponse.

create or replace function public.app_setting_bool(p_key text, p_default boolean)
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select coalesce(
    (select (value #>> '{}')::boolean from public.app_settings where key = p_key),
    p_default
  )
$fn$;

comment on function public.app_setting_bool is
  'Réglage booléen, avec repli. Jamais de valeur en dur côté application.';

create or replace function public.app_setting_text(p_key text, p_default text)
returns text
language sql
stable
security definer
set search_path = ''
as $fn$
  select coalesce(
    (select value #>> '{}' from public.app_settings where key = p_key),
    p_default
  )
$fn$;

comment on function public.app_setting_text is
  'Réglage textuel, avec repli. Jamais de valeur en dur côté application.';

revoke execute on function public.app_setting_bool(text, boolean) from public, anon, authenticated;
revoke execute on function public.app_setting_text(text, text) from public, anon, authenticated;

-- -------------------------------------------------- validation élargie
-- Remplace la version de la phase 1, qui ne connaissait qu'une clé. Les bornes
-- ne sont pas décoratives : elles disent ce qui a un sens pédagogique.

create or replace function public.app_settings_validate()
returns trigger
language plpgsql
set search_path = ''
as $fn$
declare
  v_number numeric;
  v_text   text;
begin
  -- ---------------------------------------------------------- entiers bornés
  if new.key in (
    'max_children_per_account',
    'attempts_max_tries_per_item',
    'attempts_abandon_after_minutes',
    'attempts_raw_retention_months',
    'placement_items_per_subject',
    'placement_mastery_threshold_pct'
  ) then
    if jsonb_typeof(new.value) <> 'number' then
      raise exception '% doit être un nombre.', new.key using errcode = 'check_violation';
    end if;

    v_number := (new.value #>> '{}')::numeric;

    if v_number <> floor(v_number) then
      raise exception '% doit être un entier.', new.key using errcode = 'check_violation';
    end if;

    -- Une limite à 0 fermerait l'app ; une limite démesurée ouvrirait un
    -- vecteur d'abus (création massive de profils).
    if new.key = 'max_children_per_account' and v_number not between 1 and 12 then
      raise exception 'max_children_per_account doit être un entier entre 1 et 12.'
        using errcode = 'check_violation';
    end if;

    -- Zéro essai rendrait l'exercice injouable ; au-delà de cinq, l'enfant
    -- trouve la bonne réponse en épuisant les choix, et la tentative ne mesure
    -- plus rien.
    if new.key = 'attempts_max_tries_per_item' and v_number not between 1 and 5 then
      raise exception 'attempts_max_tries_per_item doit être un entier entre 1 et 5.'
        using errcode = 'check_violation';
    end if;

    -- Moins d'une minute marquerait abandonnée une tentative où l'enfant
    -- réfléchit ; au-delà de deux heures, plus rien ne serait jamais abandonné.
    if new.key = 'attempts_abandon_after_minutes' and v_number not between 1 and 120 then
      raise exception 'attempts_abandon_after_minutes doit être un entier entre 1 et 120.'
        using errcode = 'check_violation';
    end if;

    -- Minimisation : on ne garde pas les réponses brutes d'un mineur pour
    -- toujours. Mais en dessous d'un mois, le suivi parental perd son sens.
    if new.key = 'attempts_raw_retention_months' and v_number not between 1 and 60 then
      raise exception 'attempts_raw_retention_months doit être un entier entre 1 et 60.'
        using errcode = 'check_violation';
    end if;

    -- Moins de quatre questions ne situe personne ; au-delà de quarante, le
    -- test devient une épreuve, ce qu'il n'est pas.
    if new.key = 'placement_items_per_subject' and v_number not between 4 and 40 then
      raise exception 'placement_items_per_subject doit être un entier entre 4 et 40.'
        using errcode = 'check_violation';
    end if;

    -- En dessous de 50 %, le hasard suffirait à valider un niveau ; au-dessus
    -- de 95 %, presque personne ne le validerait.
    if new.key = 'placement_mastery_threshold_pct' and v_number not between 50 and 95 then
      raise exception 'placement_mastery_threshold_pct doit être un entier entre 50 et 95.'
        using errcode = 'check_violation';
    end if;

    return new;
  end if;

  -- ---------------------------------------------------------------- booléens
  if new.key in ('attempts_hint_counts_as_correct', 'attempts_show_timer_to_child') then
    if jsonb_typeof(new.value) <> 'boolean' then
      raise exception '% doit valoir true ou false.', new.key using errcode = 'check_violation';
    end if;
    return new;
  end if;

  -- ------------------------------------------------------- textes à choix
  if new.key = 'attempts_parent_visibility' then
    v_text := new.value #>> '{}';
    if jsonb_typeof(new.value) <> 'string' or v_text not in ('aggregate', 'detail') then
      raise exception 'attempts_parent_visibility doit valoir "aggregate" ou "detail".'
        using errcode = 'check_violation';
    end if;
    return new;
  end if;

  raise exception 'Clé de réglage inconnue : %. L''ajouter demande une migration, pour que la règle soit écrite.', new.key
    using errcode = 'check_violation';
end;
$fn$;

revoke execute on function public.app_settings_validate() from public, anon, authenticated;

-- ------------------------------------------------------------------ valeurs
insert into public.app_settings (key, value, description) values
  ('attempts_max_tries_per_item', '2',
   'Essais autorisés sur une même question. Au-delà, la base refuse la tentative.'),

  ('attempts_hint_counts_as_correct', 'true',
   'Une bonne réponse après indice compte juste. La tentative garde hints_used > 0, et les badges « sans aide » l''excluent.'),

  -- Mesuré, jamais montré : un chrono visible pousse à la vitesse et pénalise
  -- les enfants dys, que ce produit vise explicitement.
  ('attempts_show_timer_to_child', 'false',
   'Affichage du chronomètre à l''enfant. Le temps est enregistré dans tous les cas, pour le suivi parental.'),

  ('attempts_abandon_after_minutes', '10',
   'Inactivité au-delà de laquelle une tentative devient abandonnée.'),

  -- Le détail réponse par réponse transforme le suivi en surveillance et coûte
  -- la confiance de l''enfant. Le parent a besoin de savoir quoi réviser, pas
  -- de relire chaque erreur.
  ('attempts_parent_visibility', '"aggregate"',
   'Ce que le parent voit : "aggregate" (progression et notions à revoir) ou "detail" (chaque réponse).'),

  ('attempts_raw_retention_months', '12',
   'Âge au-delà duquel les réponses brutes sont agrégées puis supprimées.'),

  ('placement_items_per_subject', '12',
   'Questions posées par matière lors du test de positionnement.'),

  ('placement_mastery_threshold_pct', '70',
   'Pourcentage de réussite à partir duquel un niveau est considéré comme acquis.');
