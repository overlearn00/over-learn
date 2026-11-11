-- SUPPRIMER CE QUI N'A SERVI À PERSONNE.
--
-- Défaut relevé à la recette manuelle du 11 novembre 2026 (n° 18). Rien ne se
-- supprimait, jamais. Un brouillon créé par erreur, un exercice de test, une
-- formule tarifaire essayée un après-midi : tout cela restait là, et la seule
-- issue était d'archiver — c'est-à-dire de garder en cachant. La recette
-- elle-même a laissé deux traces qu'elle ne pouvait pas nettoyer.
--
-- POURQUOI L'ARCHIVAGE NE SUFFIT PAS. Il est juste pour ce qui a vécu : un
-- exercice que des enfants ont fait porte des tentatives, et les effacer
-- fausserait leurs progrès. Il est absurde pour ce qui n'a jamais rien
-- touché — un brouillon jamais publié, jamais répondu, n'est le passé de
-- personne.
--
-- LA RÈGLE, ET ELLE EST EN BASE. Un élément est supprimable s'il est
--   * en brouillon AUJOURD'HUI ;
--   * ET n'a JAMAIS été publié — le journal le sait, et c'est pour cela qu'il
--     existe ;
--   * ET n'a jamais été tenté, pour un exercice.
-- Une formule tarifaire suit la même idée : supprimable tant qu'elle n'a pas
-- de `stripe_price_id`, c'est-à-dire tant qu'aucun paiement n'a pu s'y
-- rattacher.
--
-- « JAMAIS PUBLIÉ » SE LIT DANS LE JOURNAL et non dans la ligne : le statut
-- actuel ne dit rien du passé. Un exercice publié une semaine puis remis en
-- brouillon a été lu par des enfants ; il ne doit pas devenir supprimable
-- parce qu'on l'a dépublié. C'est l'un des usages pour lesquels le journal a
-- été écrit.
--
-- La garde est une FONCTION DE LA BASE appelée par la fonction de suppression,
-- et l'écran l'appelle aussi pour griser le bouton AVANT le clic — exactement
-- le partage de `content_publish_check` (recette, n° 17).

-- ------------------------------------------------ a-t-il déjà été publié ?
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
       and a.details ->> 'to' = 'published'
  )
$fn$;

comment on function public.content_was_published is
  'Vrai si le journal garde la trace d''une publication de cet élément. Le statut actuel ne dit rien du passé : un contenu dépublié a quand même été lu.';

revoke execute on function public.content_was_published(text, text) from public, anon, authenticated;

-- --------------------------------------- le motif qui empêche de supprimer
-- Rend NULL quand la suppression est permise, sinon une phrase. Même forme
-- que `content_publish_check` : l'écran affiche le motif, la fonction de
-- suppression le relit.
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
  if not public.is_staff(array['admin', 'editor']::public.staff_role[]) then
    raise exception 'Réservé à l''équipe éditoriale.' using errcode = 'OL033';
  end if;

  if p_entity = 'plan' then
    select stripe_price_id into v_price from public.plans where id = p_id;
    if not found then
      return 'élément introuvable';
    end if;
    if v_price is not null then
      return 'un tarif Stripe y est rattaché';
    end if;
    return null;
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

  return null;
end;
$fn$;

comment on function public.content_delete_check is
  'Le motif qui empêche de supprimer un élément, ou NULL. Même partage que content_publish_check : l''écran l''affiche avant le clic, la suppression le relit.';

revoke execute on function public.content_delete_check(text, uuid) from public, anon;
grant execute on function public.content_delete_check(text, uuid) to authenticated;

-- ----------------------------------------------------------- la suppression
create or replace function public.delete_content(p_entity text, p_id uuid)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_reason text;
  v_title text;
  v_row jsonb;
begin
  -- `content_delete_check` vérifie le rôle et lève OL033 : on ne le refait pas.
  v_reason := public.content_delete_check(p_entity, p_id);

  if v_reason is not null then
    raise exception 'Suppression impossible : %.', v_reason using errcode = 'OL065';
  end if;

  -- Le titre est lu AVANT la suppression : après, il n'y a plus rien à lire,
  -- et le journal porterait une ligne muette (recette du 11 novembre 2026,
  -- n° 10).
  if p_entity = 'exercise' then
    select to_jsonb(e) into v_row from public.exercises as e where e.id = p_id;
  elsif p_entity = 'text' then
    select to_jsonb(t) into v_row from public.texts as t where t.id = p_id;
  elsif p_entity = 'lesson' then
    select to_jsonb(l) into v_row from public.lessons as l where l.id = p_id;
  elsif p_entity = 'faq_item' then
    select to_jsonb(f) into v_row from public.faq_items as f where f.id = p_id;
  elsif p_entity = 'plan' then
    select to_jsonb(p) into v_row from public.plans as p where p.id = p_id;
  end if;

  -- `content_title_snapshot` connaît les cinq façons dont ces tables nomment
  -- leur titre : un exercice par sa consigne, une question fréquente par sa
  -- question, une formule par son nom.
  v_title := public.content_title_snapshot(coalesce(v_row, '{}'::jsonb));

  if p_entity = 'exercise' then
    delete from public.exercises where id = p_id;
  elsif p_entity = 'text' then
    delete from public.texts where id = p_id;
  elsif p_entity = 'lesson' then
    delete from public.lessons where id = p_id;
  elsif p_entity = 'faq_item' then
    delete from public.faq_items where id = p_id;
  elsif p_entity = 'plan' then
    delete from public.plans where id = p_id;
  end if;

  perform public.record_audit(
    'content_deleted',
    p_entity,
    p_id::text,
    jsonb_build_object('title', v_title)
  );
end;
$fn$;

comment on function public.delete_content is
  'Supprime un élément qui n''a servi à personne : brouillon jamais publié, jamais répondu — ou formule sans tarif Stripe. Lève OL065 avec le motif sinon. Le geste est inscrit au journal, avec le titre lu AVANT la suppression.';

revoke execute on function public.delete_content(text, uuid) from public, anon;
grant execute on function public.delete_content(text, uuid) to authenticated;

-- ------------------------------------- le TYPE d'un exercice encore vierge
-- Recette du 11 novembre 2026, n° 5. Le type ne se réglait qu'à la création :
-- un exercice rangé en « reformulation » par mégarde était condamné à être
-- retapé ailleurs. Le motif invoqué — « les tentatives déjà enregistrées
-- deviendraient incomparables » — est juste, mais il ne vaut que s'il Y A des
-- tentatives.
--
-- L'équipe ne peut pas lire `attempts` (et c'est très bien : ce sont les
-- réponses d'enfants). La question passe donc par une fonction, qui répond par
-- oui ou par non sans rien montrer.
create or replace function public.exercise_is_untouched(p_exercise_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select public.is_staff(array['admin', 'editor']::public.staff_role[])
     and exists (
       select 1 from public.exercises as e
        where e.id = p_exercise_id and e.status = 'draft'
     )
     and not public.content_was_published('exercise', p_exercise_id::text)
     and not exists (
       select 1 from public.attempts as a where a.exercise_id = p_exercise_id
     )
$fn$;

comment on function public.exercise_is_untouched is
  'Vrai si cet exercice est un brouillon jamais publié et jamais tenté : son type peut alors encore changer. Ne révèle aucune tentative, seulement oui ou non.';

revoke execute on function public.exercise_is_untouched(uuid) from public, anon;
grant execute on function public.exercise_is_untouched(uuid) to authenticated;
